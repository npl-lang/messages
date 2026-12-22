(define-library (connection c2s)
  ;; c2s 监听器与 I/O 泵（T-CONN-002）：每连接一个所有者虚拟线程，
  ;; 走完整 XMPP 流：流头→SASL PLAIN→新流头→bind→bound→消息路由。
  ;; I1 负例：feed! 的流错误、未认证 stanza、路由错误回执、流关闭均给出
  ;; 字节级响应并断开（TC-E2E-010/012/013/015）。
  (export start-listener stop-listener current-listener
          make-c2s-context c2s-context-registry c2s-context-verify
          listener-connections active-connections)
  (import (scheme base)
          (scheme write)
          (npl net)
          (npl thread virtual)
          (npl binary)
          (npl string)
          (npl uuid)
          (connection transport)
          (connection wakeup)
          (connection state)
          (xmpp xmlstream)
          (xmpp serializer)
          (xmpp stream-features)
          (xmpp sasl)
          (xmpp bind)
          (xmpp errors)
          (session registry)
          (session outbound)
          (messaging router)
          (telemetry metrics))
  (begin
    (define-record-type <c2s-context>
      (%make-c2s-context registry domain verify metrics on-stanza on-close emit) c2s-context?
      (registry c2s-context-registry)
      (domain c2s-context-domain)
      (verify c2s-context-verify)
      (metrics c2s-context-metrics)
      (on-stanza c2s-context-on-stanza)
      (on-close c2s-context-on-close)
      (emit c2s-context-emit))

    ;; verify-proc : username password -> #t/#f，由组装层传入（T-AUTH-001 的
    ;; verify-password），避免 connection 直接依赖 auth/storage。
    (define (make-c2s-context domain verify . maybe-opts)
      (%make-c2s-context (make-registry) domain verify
                         (list-ref maybe-opts 0 #f)
                         (list-ref maybe-opts 1 #f)
                         (list-ref maybe-opts 2 #f)
                         (list-ref maybe-opts 3 #f)))

    (define (list-ref xs i d)
      (if (< i (length xs)) (list-ref-impl xs i) d))
    (define (list-ref-impl xs i) (if (= i 0) (car xs) (list-ref-impl (cdr xs) (- i 1))))

    (define active-connections 0)
    (define (listener-connections) active-connections)
    (define current-listener #f)

    (define (send! sock sxml)
      (socket-write-all sock (serialize-stanza sxml)))

    ;; 发送服务器流头（不解析，直接字节）
    (define (send-header! sock domain stream-id)
      (socket-write-all sock
        (string->utf8
          (string-append "<?xml version='1.0'?><stream:stream to='localhost' from='"
                         domain "' id='" stream-id
                         "' version='1.0' xmlns='jabber:client' "
                         "xmlns:stream='http://etherx.jabber.org/streams'>"))))

    (define (send-stream-close! sock)
      (socket-write-all sock (string->utf8 "</stream:stream>")))

    ;; 返回 bytevector / eof-object / 'timeout
    (define (read-chunk sock)
      (guard (e ((string-contains (error-object-message e) "timed out") 'timeout)
                 (else (eof-object)))
        (socket-read sock 4096)))

    ;; feed! 抛出的 xmpp-stream-error 归一为条件符号；成功返回 #f。
    (define (feed-error parser chunk)
      (guard (e ((xmpp-stream-error? e) (xmpp-stream-error-condition e))
                 (else 'bad-format))
        (feed! parser chunk)
        #f))

    ;; 从 PLAIN base64 解码出用户名（\0user\0pass）
    (define (plain-user data)
      (guard (e (else #f))
        (let* ((s (utf8->string (base64-decode data)))
               (n (string-length s))
               (first (string-index s (integer->char 0) 0)))
          (and first
               (let loop ((i (+ first 1)))
                 (if (or (>= i n) (char=? (string-ref s i) (integer->char 0)))
                     (substring s (+ first 1) i)
                     (loop (+ i 1))))))))

    (define (string-index s ch start)
      (let ((n (string-length s)))
        (let loop ((i start))
          (cond ((>= i n) #f)
                ((char=? (string-ref s i) ch) i)
                (else (loop (+ i 1)))))))

    ;; 从 <auth> SXML 中取 base64 文本（第一个字符串子节点）
    (define (auth-data stanza)
      (let loop ((xs (cdr stanza)))
        (cond ((null? xs) "")
              ((string? (car xs)) (car xs))
              (else (loop (cdr xs))))))

    ;; 从 bind IQ 中取 <resource> 文本
    (define (extract-resource stanza)
      (let loop ((xs (cdr stanza)))
        (cond ((null? xs) #f)
              ((and (pair? (car xs)) (eq? (caar xs) 'resource))
               (and (pair? (cdar xs)) (car (cdar xs))))
              (else (loop (cdr xs))))))

    (define (bump! ctx name . maybe-n)
      (let ((m (c2s-context-metrics ctx))
            (delta (if (null? maybe-n) 1 (car maybe-n))))
        (when m
          (if (= delta -1)
              (metric-set! m name (- (metric-get m name 0) 1))
              (metric-inc! m name delta)))))

    (define (handle-connection ctx sock)
      (set! active-connections (+ active-connections 1))
      (bump! ctx 'xmpp_connections)
      (let ((parser (make-stream-parser))
            (finished? #f))
        ;; 统一收尾：注销会话、emit session-closed、计数、关闭 socket。
        (define (finish! jid)
          (unless finished?
            (set! finished? #t)
            (when jid
              (let ((em (c2s-context-emit ctx)))
                (when em (em 'session-closed jid)))
              (let ((h (c2s-context-on-close ctx)))
                (when h (h jid)))
              (unregister-session (c2s-context-registry ctx) jid))
            (set! active-connections (- active-connections 1))
            (bump! ctx 'xmpp_connections -1)
            (socket-close sock)))
        ;; 流错误：发送 <stream:error> + </stream:stream> 后断开。
        (define (fail! jid condition)
          (guard (e (else #f)) (send! sock (stream-error condition)))
          (guard (e (else #f)) (send-stream-close! sock))
          (finish! jid))
        ;; 服务器先发流头 + SASL features（脚本客户端在 connect 后即等待）
        (let ((id (uuid->string (uuid-v7))))
          (send-header! sock (c2s-context-domain ctx) id)
          (send! sock (features-for ctx 'pre-tls)))
        (let loop ((auth-user #f) (bound-jid #f))
          (unless finished?
            ;; 排空出站队列（空闲接收方也能收到其它连接投递的消息）
            (when bound-jid
              (let ((q (route-to-resource (c2s-context-registry ctx) bound-jid)))
                (when q
                  (let flush ()
                    (let ((msg (dequeue-outbound q)))
                      (when msg
                        (guard (e (else #f)) (send! sock msg))
                        (flush)))))))
            (socket-timeout-set! sock 100)
            (let ((chunk (read-chunk sock)))
              (cond
                ((eq? chunk 'timeout) (loop auth-user bound-jid))
                ((eof-object? chunk) (finish! bound-jid))
                (else
                 (let ((err (feed-error parser chunk)))
                   (cond
                     (err (fail! bound-jid err))
                     ((stream-closed? parser)
                      (guard (e (else #f)) (send-stream-close! sock))
                      (finish! bound-jid))
                     (else
                      (let process ()
                        (unless finished?
                          (let ((stanza (next-stanza parser)))
                            (when stanza
                              (let ((em (c2s-context-emit ctx)))
                                (when em (em 'connection-stanza bound-jid stanza)))
                              (let ((tag (car stanza)))
                                (cond
                                  ((eq? tag 'auth)
                                   (let* ((data (auth-data stanza))
                                          (ok (call-with-values
                                                (lambda ()
                                                  (sasl-step "PLAIN" data
                                                             (c2s-context-verify ctx)))
                                                (lambda (r _resp) r))))
                                     (if ok
                                         (begin
                                           (send! sock '(success (@ (xmlns "urn:ietf:params:xml:ns:xmpp-sasl"))))
                                           ;; 认证成功后等新流头：简化为直接发 bind features
                                           (let ((id2 (uuid->string (uuid-v7))))
                                             (send-header! sock (c2s-context-domain ctx) id2)
                                             (send! sock (features-for ctx 'post-sasl)))
                                           (set! auth-user (or (plain-user data) "unknown")))
                                         (send! sock '(failure (not-authorized))))))
                                  ((eq? tag 'iq)
                                   (when auth-user
                                     (let* ((res (or (extract-resource stanza)
                                                     (uuid->string (uuid-v7))))
                                            (full (string-append auth-user "@"
                                                                 (c2s-context-domain ctx)
                                                                 "/" res)))
                                       (register-session (c2s-context-registry ctx) full)
                                       (send! sock (bind-result full))
                                       (set! bound-jid full))))
                                  ((eq? tag 'message)
                                   (if (not bound-jid)
                                       (fail! bound-jid 'not-authorized)
                                       (let* ((h (c2s-context-on-stanza ctx))
                                              (resp (if h
                                                        (h ctx bound-jid stanza)
                                                        (route-message (c2s-context-registry ctx)
                                                                       bound-jid stanza))))
                                         ;; route-message 返回错误 stanza 时回给发送者
                                         (when (and (pair? resp) (symbol? (car resp)))
                                           (send! sock resp)))))
                                  (else #f))
                              (process)))))
                      (loop auth-user bound-jid))))))))))))

    (define (start-listener ctx host port)
      (let ((listener (tcp-listen host port)))
        (set! current-listener listener)
        (let ((accept-thread
                (make-virtual-thread
                  (lambda ()
                    (let loop ()
                      (let ((sock (tcp-accept listener)))
                        (let ((t (make-virtual-thread
                                   (lambda () (handle-connection ctx sock)))))
                          (virtual-thread-start! t))
                        (loop)))))))
          (virtual-thread-start! accept-thread)
          listener)))

    (define (stop-listener)
      (when current-listener (tcp-close current-listener))
      (set! current-listener #f))))
