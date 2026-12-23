(define-library (xmpp sasl)
  ;; SASL 机制全量（T-XMPP-007 / T-XMPP-013）：
  ;; 优先级 SCRAM-SHA-256-PLUS > SCRAM-SHA-1-PLUS > SCRAM-SHA-256 >
  ;; SCRAM-SHA-1 > EXTERNAL > PLAIN；PLAIN 仅 TLS+配置开启或 I1 loopback 偏离。
  (export advertise-sasl sasl-select sasl-step plain-allowed?
          sasl-mechanisms sasl-priority)
  (import (scheme base)
          (scheme cxr)
          (npl binary)
          (npl string))
  (begin
    ;; 优先级全集（TC-XMPP-070）
    (define sasl-priority
      '("SCRAM-SHA-256-PLUS" "SCRAM-SHA-1-PLUS" "SCRAM-SHA-256"
        "SCRAM-SHA-1" "EXTERNAL" "PLAIN"))

    (define (ctx-ref ctx key)
      (let ((p (and ctx (assq key ctx)))) (and p (cdr p))))

    (define (loopback-host? h)
      (and (string? h)
           (or (string=? h "localhost")
               (string=? h "127.0.0.1")
               (string=? h "::1"))))

    ;; plain-allowed? : ctx -> #t/#f
    ;; TLS + allow-plaintext 开启，或 I1 loopback 明文偏离（TC-XMPP-046/072/073）。
    (define (plain-allowed? ctx)
      (and (ctx-ref ctx 'allow-plaintext)
           (or (ctx-ref ctx 'tls)
               (loopback-host? (ctx-ref ctx 'xmpp-host)))))

    (define (filter pred xs)
      (let loop ((ys xs) (acc '()))
        (cond ((null? ys) (reverse acc))
              ((pred (car ys)) (loop (cdr ys) (cons (car ys) acc)))
              (else (loop (cdr ys) acc)))))

    (define (ends-with? s suffix)
      (let ((n (string-length s)) (k (string-length suffix)))
        (and (>= n k)
             (string=? (substring s (- n k) n) suffix))))

    ;; sasl-mechanisms : ctx -> 机制字符串列表（按优先级排序）
    ;; cb 能力开启才广播 -PLUS；EXTERNAL 仅 s2s 显式开启时广播；PLAIN 排最后。
    (define (sasl-mechanisms ctx)
      (let ((cb (ctx-ref ctx 'channel-binding))
            (external (ctx-ref ctx 'external))
            (tls (ctx-ref ctx 'tls))
            (plain (plain-allowed? ctx)))
        (filter
          (lambda (m)
            (cond ((ends-with? m "-PLUS") cb)
                  ((string=? m "EXTERNAL") external)
                  ((string=? m "PLAIN") (or plain (not ctx)))
                  (else #t)))
          sasl-priority)))

    ;; sasl-select : offered (列表或逗号串) -> 最高优先级机制 | #f
    (define (sasl-select offered)
      (let ((off (cond ((string? offered) (split-comma offered))
                       ((list? offered) offered)
                       (else '()))))
        (let loop ((ps sasl-priority))
          (cond ((null? ps) #f)
                ((member (car ps) off) (car ps))
                (else (loop (cdr ps)))))))

    (define (split-comma s)
      (let ((n (string-length s)))
        (let loop ((i 0) (start 0) (acc '()))
          (cond ((= i n) (reverse (cons (substring s start n) acc)))
                ((char=? (string-ref s i) #\,)
                 (loop (+ i 1) (+ i 1)
                       (cons (substring s start i) acc)))
                (else (loop (+ i 1) start acc))))))

    (define (advertise-sasl . maybe-ctx)
      (let ((ctx (if (null? maybe-ctx) #f (car maybe-ctx))))
        (append
          (list 'mechanisms
                (list '@ (list 'xmlns "urn:ietf:params:xml:ns:xmpp-sasl")))
          (map (lambda (m) (list 'mechanism m)) (sasl-mechanisms ctx)))))

    ;; sasl-step : mechanism data verify-proc -> (values continue? response-SXML)
    ;; PLAIN: 解码 base64，按 NUL 分成 authzid/user/pass；verify-proc 校验 user/pass。
    ;; SCRAM-*: 由 (xmpp scram) 的多步状态机处理（T-XMPP-014）。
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
                (else (loop (+ i 1) start acc))))))))
