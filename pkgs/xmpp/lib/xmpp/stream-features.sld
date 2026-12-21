(define-library (xmpp stream-features)
  ;; stream features（T-XMPP-006）：按阶段返回 SXML features。
  ;; I1 明文：pre-tls 只有 mechanisms(PLAIN)，post-sasl 只有 bind，post-bind 空。
  (export features-for)
  (import (scheme base))
  (begin
    (define (features-for ctx phase)
      (case phase
        ((pre-tls)
         (list 'stream:features
               (list 'mechanisms
                     (list '@ (list 'xmlns "urn:ietf:params:xml:ns:xmpp-sasl"))
                     (list 'mechanism "PLAIN"))))
        ((post-sasl)
         (list 'stream:features
               (list 'bind
                     (list '@ (list 'xmlns "urn:ietf:params:xml:ns:xmpp-bind")))))
        ((post-bind) (list 'stream:features))
        (else (error "features-for: unknown phase" phase))))))
