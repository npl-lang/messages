(define-library (xmpp errors)
  ;; stanza/流错误全表（T-XMPP-005 / I2 T-XMPP-010）：
  ;; RFC 6120 §8.3.3 的 22 条 stanza 条件 + §4.9.3 的 25 条流错误条件 + HTTP-like 码表。
  (export stanza-error stream-error condition->http-like
          stanza-conditions stream-conditions)
  (import (scheme base)
          (scheme cxr))
  (begin
    ;; (条件 . 错误类型)，RFC 6120 §8.3.3 全表
    (define stanza-conditions
      '((bad-request . modify)
        (conflict . cancel)
        (feature-not-implemented . cancel)
        (forbidden . auth)
        (gone . modify)
        (internal-server-error . cancel)
        (item-not-found . cancel)
        (jid-malformed . modify)
        (not-acceptable . modify)
        (not-allowed . cancel)
        (not-authorized . auth)
        (policy-violation . modify)
        (recipient-unavailable . wait)
        (redirect . modify)
        (registration-required . auth)
        (remote-server-not-found . cancel)
        (remote-server-timeout . wait)
        (resource-constraint . wait)
        (service-unavailable . cancel)
        (subscription-required . auth)
        (undefined-condition . cancel)
        (unexpected-request . wait)))

    ;; RFC 6120 §4.9.3 全表（25 条）
    (define stream-conditions
      '(bad-format bad-namespace-prefix conflict connection-timeout
        host-gone host-unknown improper-addressing internal-server-error
        invalid-from invalid-namespace invalid-xml not-authorized
        not-well-formed policy-violation remote-connection-failed reset
        resource-constraint restricted-xml see-other-host system-shutdown
        undefined-condition unsupported-encoding unsupported-feature
        unsupported-stanza-type unsupported-version))

    (define (condition-type c)
      (let ((p (assq c stanza-conditions)))
        (if p (cdr p) 'cancel)))

    (define (normalize c)
      (if (assq c stanza-conditions) c 'undefined-condition))

    (define (normalize-stream c)
      (if (memq c stream-conditions) c 'undefined-condition))

    (define (a->s x) (if (symbol? x) (symbol->string x) x))

    (define (orig-attrs-of orig)
      (if (and (pair? orig) (pair? (cdr orig))
               (pair? (cadr orig)) (eq? (caadr orig) '@))
          (cdadr orig)
          '()))

    (define (stanza-error orig condition type . maybe-text)
      (let ((c (normalize condition)))
        (let ((type (a->s type)))
          (let ((orig-attrs (orig-attrs-of orig)))
            (let ((cond-node (list c
                                   (list '@
                                         (list 'xmlns
                                               "urn:ietf:params:xml:ns:xmpp-stanzas")))))
              (let ((err-attrs (list (list 'type (a->s type))))
                    (children (list cond-node)))
                (let ((children
                        (if (and (pair? maybe-text) (car maybe-text))
                            (append children
                                    (list (list 'text
                                                (list '@ (list 'xml:lang "en"))
                                                (car maybe-text))))
                            children)))
                  (let ((err (cons 'error (cons (cons '@ err-attrs) children))))
                    (if (null? orig-attrs)
                        (cons (car orig) (list err))
                        (cons (car orig) (cons (cons '@ orig-attrs) (list err))))))))))))

    (define (stream-error condition)
      (let ((c (normalize-stream condition)))
        (list 'stream:error
              (list c (list '@ (list 'xmlns
                                     "urn:ietf:params:xml:ns:xmpp-streams"))))))

    ;; RFC 6120 §8.3.3 HTTP-like 等价码；gone/redirect 约束到 400..599 区间。
    (define (condition->http-like c)
      (case (normalize c)
        ((bad-request jid-malformed unexpected-request) 400)
        ((not-authorized) 401)
        ((forbidden not-allowed policy-violation) 403)
        ((item-not-found recipient-unavailable remote-server-not-found) 404)
        ((gone) 410)
        ((not-acceptable) 406)
        ((conflict) 409)
        ((registration-required subscription-required) 407)
        ((feature-not-implemented) 501)
        ((remote-server-timeout) 504)
        ((service-unavailable) 503)
        ((internal-server-error resource-constraint undefined-condition) 500)
        ((redirect) 400)
        (else 500)))))
