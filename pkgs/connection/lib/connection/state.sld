(define-library (connection state)
  ;; 会话状态机（T-CONN-003）：await-header → await-auth → await-bind → bound。
  ;; 非认证阶段发 stanza 拒绝；bound 后未知 stanza 回错误但不断链。
  (export make-session session-phase session-phase-set! session-handle session-close
          session-full-jid session-set-full-jid!)
  (import (scheme base)
          (scheme cxr)
          (xmpp errors))
  (begin
    (define-record-type <session>
      (%make-session phase full-jid) session?
      (phase session-phase session-phase-set!)
      (full-jid session-full-jid session-full-jid-set!))

    (define (make-session) (%make-session 'await-header #f))

    (define (session-set-full-jid! s jid) (session-full-jid-set! s jid))

    (define (tag-of s)
      (if (and (pair? s) (symbol? (car s))) (car s) #f))

    (define (attr-of s name)
      (if (and (pair? s) (pair? (cdr s)) (pair? (cadr s)) (eq? (caadr s) '@))
          (let loop ((xs (cdadr s)))
            (cond ((null? xs) #f)
                  ((eq? (caar xs) name)
                   (let ((d (cdar xs)))
                     (if (pair? d) (car d) d)))
                  (else (loop (cdr xs)))))
          #f))

    (define (unsupported stanza cond)
      (stanza-error stanza cond 'cancel))

    (define (service-unavailable stanza)
      (stanza-error stanza 'service-unavailable 'cancel))

    (define (feature-not-implemented stanza)
      (stanza-error stanza 'feature-not-implemented 'cancel))

    ;; session-handle : session stanza -> response-SXML | #f
    ;; 返回 #f 表示无响应（如服务器内部动作）。
    (define (session-handle s stanza)
      (let ((phase (session-phase s))
            (tag (tag-of stanza)))
        (cond
          ((eq? phase 'await-header)
           (if (eq? tag 'stream:stream)
               (begin (session-phase-set! s 'await-auth)
                      (list 'stream:features))  ; 实际 features 由上层替换
               (stream-error 'not-authorized)))
          ((eq? phase 'await-auth)
           (if (eq? tag 'auth)
               (begin (session-phase-set! s 'await-header)  ; RFC: 认证后新流
                      (list 'success (list '@ (list 'xmlns "urn:ietf:params:xml:ns:xmpp-sasl"))))
               (stream-error 'not-authorized)))
          ((eq? phase 'await-bind)
           ;; 认证后新流头 → await-bind；收到 bind IQ → bound
           (if (eq? tag 'iq)
               (begin (session-phase-set! s 'bound)
                      stanza)
               (stream-error 'bad-format)))
          ((eq? phase 'bound)
           (cond
             ((eq? tag 'presence) (unsupported stanza 'service-unavailable))
             ((eq? tag 'iq)
              (if (member (attr-of stanza 'type) '("get" "set"))
                  (feature-not-implemented stanza)
                  #f))
             ((eq? tag 'message)
              (if (string=? (or (attr-of stanza 'type) "") "groupchat")
                  (service-unavailable stanza)
                  stanza))
             (else (service-unavailable stanza))))
          (else (stream-error 'bad-format)))))

    (define (session-close s)
      (session-phase-set! s 'closed))))
