(define-library (encryption channel-binding)
  ;; TLS 通道绑定（T-ENC-004 / RFC 5929 / RFC 5802 §6）：
  ;; tls-server-end-point 与 tls-exporter，以及 SCRAM-PLUS 的 c= 构造。
  (export server-end-point exporter tls-session-cb
          scram-plus-cbind cbind-matches?)
  (import (scheme base)
          (npl crypto)
          (npl binary)
          (npl tls))
  (begin
    ;; server-end-point : cert-der -> SHA-256 bytevector（RFC 5929 常见情形）
    (define (server-end-point cert-der)
      (crypto-digest 'sha256 cert-der))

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
