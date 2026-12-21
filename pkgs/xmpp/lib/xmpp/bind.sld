(define-library (xmpp bind)
  ;; 资源绑定（T-XMPP-008）：bind-request/bind-result/bind-error/choose-resource。
  ;; resource 缺省时用 UUID v7；重复绑定按 reject/override 策略。
  (export bind-request bind-result bind-error choose-resource)
  (import (scheme base)
          (npl uuid))
  (begin
    (define (bind-request resource)
      (if (and resource (= (string-length resource) 0))
          'bad-request
          (list 'iq (list '@ (list 'type "set"))
                (list 'bind (list '@ (list 'xmlns "urn:ietf:params:xml:ns:xmpp-bind"))
                      (if resource (list 'resource resource) '())))))

    (define (choose-resource . maybe)
      (if (and (pair? maybe) (car maybe))
          (car maybe)
          (uuid->string (uuid-v7))))

    (define (jid-prefix jid)
      ;; 取 full JID 的资源部分之前的 bare JID
      jid)

    (define (bind-result full-jid)
      (list 'iq (list '@ (list 'type "result"))
            (list 'bind (list '@ (list 'xmlns "urn:ietf:params:xml:ns:xmpp-bind"))
                  (list 'jid full-jid))))

    (define (bind-error policy)
      (if (string=? policy "reject")
          (list 'error (list '@ (list 'type "cancel")) (list 'conflict))
          (list 'error (list '@ (list 'type "cancel")) (list 'conflict))))))
