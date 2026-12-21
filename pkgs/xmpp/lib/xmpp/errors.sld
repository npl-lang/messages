(define-library (xmpp errors)
  ;; stanza/流错误子集（T-XMPP-005）：6 个 I1 条件 + 类型映射 + stream-error。
  (export stanza-error stream-error condition->http-like)
  (import (scheme base)
          (scheme cxr))
  (begin
    (define conditions
      '((bad-request . modify)
        (conflict . cancel)
        (not-authorized . auth)
        (service-unavailable . cancel)
        (item-not-found . cancel)
        (recipient-unavailable . wait)
        (feature-not-implemented . cancel)
        (undefined-condition . cancel)))

    (define (condition-type c)
      (let ((p (assq c conditions)))
        (if p (cdr p) 'cancel)))

    (define (normalize c)
      (if (assq c conditions) c 'undefined-condition))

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
      (let ((c condition))
        (list 'stream:error
              (list c (list '@ (list 'xmlns
                                     "urn:ietf:params:xml:ns:xmpp-streams"))))))

    (define (condition->http-like c)
      (case (normalize c)
        ((bad-request) 400)
        ((not-authorized) 401)
        ((item-not-found) 404)
        ((conflict) 409)
        ((service-unavailable undefined-condition recipient-unavailable) 503)
        (else 500)))))
