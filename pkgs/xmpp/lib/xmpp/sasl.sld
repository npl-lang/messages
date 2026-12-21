(define-library (xmpp sasl)
  ;; SASL PLAIN（T-XMPP-007）：advertise/select/step；PLAIN = base64(\0user\0pass)。
  ;; plain-allowed? 仅 I1 明文 loopback 模式（allow-plaintext=#t 且 host 回环）。
  (export advertise-sasl sasl-select sasl-step plain-allowed?)
  (import (scheme base)
          (scheme cxr)
          (npl binary)
          (npl string))
  (begin
    (define (advertise-sasl)
      (list 'mechanisms
            (list '@ (list 'xmlns "urn:ietf:params:xml:ns:xmpp-sasl"))
            (list 'mechanism "PLAIN")))

    (define (sasl-select mechanism)
      (if (string=? mechanism "PLAIN") "PLAIN" #f))

    ;; sasl-step : mechanism data verify-proc -> (values continue? response-SXML)
    ;; PLAIN: 解码 base64，按 NUL 分成 authzid/user/pass；verify-proc 校验 user/pass。
    (define (sasl-step mechanism data verify)
      (if (not (string=? mechanism "PLAIN"))
          (values #f (list 'failure (list 'not-authorized)))
          (guard (_ (else (values #f (list 'failure (list 'not-authorized)))))
            (let* ((bv (base64-decode data))
                   (s (utf8->string bv))
                   (parts (split-nul s)))
              (if (or (< (length parts) 3)
                      (not (string=? (car parts) "")))
                  (values #f (list 'failure (list 'not-authorized)))
                  (let ((user (cadr parts)) (pass (caddr parts)))
                    (if (verify user pass)
                        (values #t (list 'success
                                         (list '@ (list 'xmlns
                                                        "urn:ietf:params:xml:ns:xmpp-sasl"))))
                        (values #f (list 'failure (list 'not-authorized))))))))))

    (define (split-nul s)
      (let ((n (string-length s)))
        (let loop ((i 0) (start 0) (acc '()))
          (cond ((= i n) (reverse (cons (substring s start n) acc)))
                ((char=? (string-ref s i) (integer->char 0))
                 (loop (+ i 1) (+ i 1) (cons (substring s start i) acc)))
                (else (loop (+ i 1) start acc))))))

    (define (plain-allowed? ctx)
      (let ((allow (and ctx (assq 'allow-plaintext ctx)))
            (host (and ctx (assq 'xmpp-host ctx))))
        (and allow (cdr allow)
             host (let ((h (cdr host)))
                    (or (string=? h "localhost")
                        (string=? h "127.0.0.1")
                        (string=? h "::1"))))))))
