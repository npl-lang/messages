(define-library (connection c2s)
  ;; c2s 监听器与 I/O 泵（T-CONN-002 / I2 T-CONN-004）：每连接一个所有者虚拟线程，
  ;; 走完整 XMPP 流：流头→STARTTLS→SASL→新流头→bind→bound→消息路由。
  ;; I1 负例：feed! 的流错误、未认证 stanza、路由错误回执、流关闭均给出
  ;; 字节级响应并断开（TC-E2E-010/012/013/015）。
  (export start-listener stop-listener current-listener
          make-c2s-context c2s-context-registry c2s-context-verify
          listener-connections active-connections)
  (import (scheme base)
          (scheme write)
          (scheme cxr)
          (npl net)
          (npl thread virtual)
          (npl binary)
          (npl string)
          (npl uuid)
          (npl tls)
          (connection transport)
          (connection wakeup)
          (connection state)
          (connection tls-io)
          (xmpp xmlstream)
          (xmpp serializer)
          (xmpp stream-features)
          (xmpp sasl)
          (xmpp bind)
          (xmpp errors)
          (session registry)
          (session outbound)
          (messaging router)
          (messaging offline)
          (messaging mam)
          (xmpp xep-iq)
          (storage dialect)
          (telemetry metrics))
  (begin
    (define-record-type <c2s-context>
      (%make-c2s-context registry domain verify metrics on-stanza on-close emit tls-config storage) c2s-context?
      (registry c2s-context-registry)
      (domain c2s-context-domain)
      (verify c2s-context-verify)
      (metrics c2s-context-metrics)
      (on-stanza c2s-context-on-stanza)
      (on-close c2s-context-on-close)
      (emit c2s-context-emit)
      (tls-config c2s-context-tls-config)
      (storage c2s-context-storage))

    ;; verify-proc : username password -> #t/#f，由组装层传入（T-AUTH-001 的
    ;; verify-password），避免 connection 直接依赖 auth/storage。
    ;; opts: metrics on-stanza on-close emit tls-config storage
    (define (make-c2s-context domain verify . maybe-opts)
      (%make-c2s-context (make-registry) domain verify
                         (opt-ref maybe-opts 0 #f)
                         (opt-ref maybe-opts 1 #f)
                         (opt-ref maybe-opts 2 #f)
                         (opt-ref maybe-opts 3 #f)
                         (opt-ref maybe-opts 4 #f)
                         (opt-ref maybe-opts 5 #f)))

    (define (opt-ref xs i d)
      (if (< i (length xs)) (list-ref-impl xs i) d))
    (define (list-ref-impl xs i) (if (= i 0) (car xs) (list-ref-impl (cdr xs) (- i 1))))

    (define active-connections 0)
    (define (listener-connections) active-connections)
    (define current-listener #f)

    ;; out! : bytevector -> 写出（明文 socket 或 TLS 会话）
    (define (send! out! sxml)
      (out! (serialize-stanza sxml)))

    (define (send-header! out! domain stream-id)
      (out! (string->utf8
              (string-append "<?xml version='1.0'?><stream:stream to='localhost' from='"
                             domain "' id='" stream-id
                             "' version='1.0' xmlns='jabber:client' "
                             "xmlns:stream='http://etherx.jabber.org/streams'>"))))

    (define (send-stream-close! out!)
      (out! (string->utf8 "</stream:stream>")))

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

    ;; 阶段 features：有 TLS 配置时 pre-tls 广播 STARTTLS(required)；
    ;; STARTTLS 后广播 mechanisms；无 TLS 配置时沿用 I1 明文 PLAIN。
    (define (sasl-features)
      (list 'stream:features
            (list 'mechanisms
                  (list '@ (list 'xmlns "urn:ietf:params:xml:ns:xmpp-sasl"))
                  (list 'mechanism "PLAIN"))))

    (define (starttls-features)
      (list 'stream:features
            (list 'starttls
                  (list '@ (list 'xmlns "urn:ietf:params:xml:ns:xmpp-tls"))
                  (list 'required))))

    (define (features-of ctx phase)
      (cond ((and (eq? phase 'pre-tls) (c2s-context-tls-config ctx))
             (starttls-features))
            ((eq? phase 'post-tls) (sasl-features))
            ((eq? phase 'pre-tls) (sasl-features))
            (else (features-for ctx phase))))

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

    (define (attr-of-stanza s name)
      (if (and (pair? s) (pair? (cdr s)) (pair? (cadr s)) (eq? (caadr s) '@))
          (let loop ((xs (cdadr s)))
            (cond ((null? xs) #f)
                  ((eq? (caar xs) name)
                   (let ((d (cdar xs))) (if (pair? d) (car d) d)))
                  (else (loop (cdr xs)))))
          #f))

    (define (bare-of jid)
      (let ((n (string-length jid)))
        (let loop ((i 0))
          (cond ((>= i n) jid)
                ((char=? (string-ref jid i) #\/) (substring jid 0 i))
                (else (loop (+ i 1)))))))

    (define (contains-symbol? x sym)
      (cond ((eq? x sym) #t)
            ((pair? x) (or (contains-symbol? (car x) sym)
                           (contains-symbol? (cdr x) sym)))
            (else #f)))

    (define (row-ref row name)
      (let loop ((xs row))
        (cond ((null? xs) #f)
              ((equal? (if (symbol? (caar xs))
                           (symbol->string (caar xs))
                           (caar xs))
                       name)
               (cdar xs))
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
            (finished? #f)
            (tls-sess #f))
        ;; 统一写出：TLS 握手后切到加密通道（单所有者）
        (define (out! bv)
          (if tls-sess
              (tls-write-all! tls-sess sock bv)
              (socket-write-all sock bv)))
        ;; 统一读入：TLS 握手后先 feed 记录再读解密字节
        (define (in!)
          (let ((raw (read-chunk sock)))
            (if tls-sess (tls-read-chunk tls-sess raw) raw)))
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
            (when tls-sess (tls-session-close! tls-sess))
            (set! active-connections (- active-connections 1))
            (bump! ctx 'xmpp_connections -1)
            (socket-close sock)))
        ;; 流错误：发送 <stream:error> + </stream:stream> 后断开。
        (define (fail! jid condition)
          (guard (e (else #f)) (send! out! (stream-error condition)))
          (guard (e (else #f)) (send-stream-close! out!))
          (finish! jid))
        ;; 回调/字符串响应统一出口
        (define (respond! r)
          (cond ((string? r) (out! (string->utf8 r)))
                ((bytevector? r) (out! r))
                ((pair? r) (send! out! r))
                (else #f)))
        ;; MAM 查询：结果逐条 + <fin>（T-XEP-021 / T-MSG-005）
        (define (handle-mam! iq-stanza owner)
          (let* ((qid (mam-query-id-of iq-stanza))
                 (rows (if (c2s-context-storage ctx)
                           (mam-records (c2s-context-storage ctx) owner)
                           '())))
            (for-each
              (lambda (r)
                (respond! (mam-result-xml
                            qid
                            (row-ref r "stanza_id")
                            (row-ref r "stanza")
                            (delay-stamp (row-ref r "ts")))))
              rows)
            (respond! (mam-fin-xml qid (length rows) #t))))
        ;; 服务器先发流头 + 阶段 features
        (let ((id (uuid->string (uuid-v7))))
          (send-header! out! (c2s-context-domain ctx) id)
          (send! out! (features-of ctx 'pre-tls)))
        (let loop ((auth-user #f) (bound-jid #f))
          (unless finished?
            ;; 排空出站队列（空闲接收方也能收到其它连接投递的消息）
            (when bound-jid
              (let ((q (route-to-resource (c2s-context-registry ctx) bound-jid)))
                (when q
                  (let flush ()
                    (let ((msg (dequeue-outbound q)))
                      (when msg
                        (guard (e (else #f)) (send! out! msg))
                        (flush)))))))
            (socket-timeout-set! sock 100)
            (let ((chunk (in!)))
              (cond
                ((eq? chunk 'timeout) (loop auth-user bound-jid))
                ((eof-object? chunk) (finish! bound-jid))
                ((eq? chunk #f) (loop auth-user bound-jid))
                (else
                 (let ((err (feed-error parser chunk)))
                   (cond
                     (err (fail! bound-jid err))
                     ((stream-closed? parser)
                      (guard (e (else #f)) (send-stream-close! out!))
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
                                  ((eq? tag 'starttls)
                                   (if (not (c2s-context-tls-config ctx))
                                       (fail! bound-jid 'bad-format)
                                       (begin
                                         (send! out! '(proceed (@ (xmlns "urn:ietf:params:xml:ns:xmpp-tls"))))
                                         (let ((sess (make-tls-session (c2s-context-tls-config ctx))))
                                           (tls-handshake-loop! sess sock
                                             (lambda () (read-chunk sock)))
                                           (set! tls-sess sess)
                                           (reset-parser! parser)
                                           (send-header! out! (c2s-context-domain ctx)
                                                         (uuid->string (uuid-v7)))
                                           (send! out! (features-of ctx 'post-tls))))))
                                  ((eq? tag 'auth)
                                   (if (and (c2s-context-tls-config ctx) (not tls-sess))
                                       (fail! bound-jid 'policy-violation)
                                       (let* ((data (auth-data stanza))
                                              (ok (call-with-values
                                                    (lambda ()
                                                      (sasl-step "PLAIN" data
                                                                 (c2s-context-verify ctx)))
                                                    (lambda (r _resp) r))))
                                         (if ok
                                             (begin
                                               (send! out! '(success (@ (xmlns "urn:ietf:params:xml:ns:xmpp-sasl"))))
                                               ;; 认证成功后等新流头：简化为直接发 bind features
                                               (let ((id2 (uuid->string (uuid-v7))))
                                                 (send-header! out! (c2s-context-domain ctx) id2)
                                                 (send! out! (features-for ctx 'post-sasl)))
                                               (set! auth-user (or (plain-user data) "unknown")))
                                             (send! out! '(failure (not-authorized)))))))
                                  ((eq? tag 'iq)
                                   (cond
                                     ((not auth-user) (fail! bound-jid 'not-authorized))
                                     (bound-jid
                                      (if (mam-query-node? stanza)
                                          (handle-mam! stanza (bare-of bound-jid))
                                          (let ((rs (iq-response stanza)))
                                            (when rs (for-each respond! rs)))))
                                     (else
                                      (let* ((res (or (extract-resource stanza)
                                                      (uuid->string (uuid-v7))))
                                             (full (string-append auth-user "@"
                                                                  (c2s-context-domain ctx)
                                                                  "/" res)))
                                        (register-session (c2s-context-registry ctx) full)
                                        (send! out! (bind-result full
                                                      (attr-of-stanza stanza 'id)))
                                        (set! bound-jid full)
                                        ;; 上线投递离线消息（XEP-0203 延迟戳）
                                        (when (c2s-context-storage ctx)
                                          (for-each
                                            (lambda (pair)
                                              (respond! (with-delay-stamp
                                                          (car pair)
                                                          (delay-stamp (cdr pair)))))
                                            (fetch-offline! (c2s-context-storage ctx)
                                                            (bare-of full))))))))
                                  ((eq? tag 'message)
                                   (if (not bound-jid)
                                       (fail! bound-jid 'not-authorized)
                                       (let* ((h (c2s-context-on-stanza ctx))
                                              (resp (if h
                                                        (h ctx bound-jid stanza)
                                                        (route-message (c2s-context-registry ctx)
                                                                       bound-jid stanza))))
                                         ;; 归档（发件人 out；离线时收件人 in + 离线表）
                                         ;; 归档失败不得影响 stanza 路由（不记录正文）
                                         (guard (e (else #f))
                                         (when (c2s-context-storage ctx)
                                           (let* ((st (c2s-context-storage ctx))
                                                  (text (utf8->string (serialize-stanza stanza)))
                                                  (to (bare-of (or (attr-of-stanza stanza 'to) "")))
                                                  (sid (or (attr-of-stanza stanza 'id)
                                                           (uuid->string (uuid-v7))))
                                                  (ts (now-ms)))
                                             (let ((delivered (with-from-attr text bound-jid)))
                                               (archive-message! st bound-jid to "out" ts delivered sid "c2s")
                                               (when (contains-symbol? resp 'recipient-unavailable)
                                                 (store-offline! st to bound-jid delivered)
                                                 (archive-message! st to bound-jid "in" ts delivered sid "c2s"))))))
                                         ;; route-message 返回错误 stanza 时回给发送者
                                         (when (and (pair? resp) (symbol? (car resp)))
                                           (send! out! resp)))))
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
