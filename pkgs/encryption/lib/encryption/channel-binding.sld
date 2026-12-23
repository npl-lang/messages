(define-library (encryption channel-binding)
  ;; TLS 通道绑定（T-ENC-004 / RFC 5929 / RFC 5802 §6）：
  ;; tls-server-end-point 与 tls-exporter，以及 SCRAM-PLUS 的 c= 构造。
  (export server-end-point server-end-point-from-pem exporter tls-session-cb
          scram-plus-cbind cbind-matches?)
  (import (scheme base)
          (npl crypto)
          (npl binary)
          (npl tls))
  (begin
    ;; server-end-point : cert-der -> SHA-256 bytevector（RFC 5929 常见情形）
    (define (server-end-point cert-der)
      (crypto-digest 'sha256 cert-der))

    ;; server-end-point-from-pem : cert-pem (bytevector|string) -> SHA-256(DER)
    ;; RFC 5929 / RFC 9266：服务端用自身证书的 DER 哈希（而非对端证书）。
    (define (server-end-point-from-pem pem)
      (let* ((s (if (bytevector? pem) (utf8->string pem) pem))
             (b (substr-index s "-----BEGIN CERTIFICATE-----"))
             (e (substr-index s "-----END CERTIFICATE-----")))
        (unless (and b e (> e b))
          (error "server-end-point-from-pem: invalid PEM"))
        (let* ((body (substring s (+ b 27) e))
               (clean (string-filter
                        (lambda (c) (not (or (char=? c #\newline)
                                             (char=? c #\return)
                                             (char=? c #\space))))
                        body)))
          (server-end-point (base64-decode clean)))))

    (define (substr-index hay needle)
      (let ((n (string-length needle)) (len (string-length hay)))
        (let loop ((i 0))
          (cond ((> i (- len n)) #f)
                ((string=? (substring hay i (+ i n)) needle) i)
                (else (loop (+ i 1)))))))

    (define (string-filter pred s)
      (let ((n (string-length s)))
        (let loop ((i 0) (acc '()))
          (if (= i n)
              (apply string-append (reverse acc))
              (let ((c (string-ref s i)))
                (loop (+ i 1) (cons (if (pred c) (string c) "") acc)))))))

    ;; exporter : tls-session -> 32 字节 tls-exporter CB
    (define (exporter sess)
      (tls-session-channel-binding sess 'tls-exporter))

    ;; tls-session-cb : tls-session -> CB bytevector | #f
    ;; 优先 tls-server-end-point（RFC 5929）；无证书时退回 tls-exporter。
    (define (tls-session-cb sess)
      (guard (e (else (guard (e2 (else #f))
                        (exporter sess))))
        (tls-session-channel-binding sess 'tls-server-end-point)))

    ;; scram-plus-cbind : gs2-header cbind-bv -> "c=..." 字符串
    ;; 如 c=base64("n,,ssl-server-end-point=<base64(cert hash)>")
    (define (scram-plus-cbind gs2-header cbind-bv)
      (let* ((cb-type (if (equal? gs2-header "y,,")
                          "tls-exporter"
                          "ssl-server-end-point"))
             (payload (string-append gs2-header cb-type "="
                                     (base64-encode cbind-bv))))
        (string-append "c=" (base64-encode (string->utf8 payload)))))

    ;; cbind-matches? : expected-bv actual-bv -> #t/#f（常量时间比较）
    (define (cbind-matches? expected actual)
      (and (bytevector? expected) (bytevector? actual)
           (bytevector-constant-time=? expected actual)))))
