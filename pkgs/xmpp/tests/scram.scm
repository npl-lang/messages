(import (scheme base)
        (scheme cxr)
        (npl test)
        (npl binary)
        (npl crypto)
        (npl string)
        (xmpp scram))

(test-begin "xmpp-scram")

;; ---- TC-XMPP-074 RFC 5802 §5 SHA-1 全流程向量 ----
(let* ((algorithm "SCRAM-SHA-1")
       (salt "QSXCR+Q6sek8bf92")
       (iterations 4096)
       (salted (crypto-pbkdf2-hmac 'sha1 "pencil" (base64-decode salt) iterations 20))
       (client-key (crypto-hmac 'sha1 salted (string->utf8 "Client Key")))
       (stored-key (base64-encode (crypto-digest 'sha1 client-key)))
       (server-key (base64-encode (crypto-hmac 'sha1 salted (string->utf8 "Server Key"))))
       (cn "fyko+d2lbbFgONRv9qkxdawL")
       (sn "3rfcNHYJY1ZVvWVs7j"))
  (let-values (((bare full) (scram-client-first "user" cn)))
    (test-equal "TC-XMPP-074 client-first bare" "n=user,r=fyko+d2lbbFgONRv9qkxdawL" bare)
    (test-equal "TC-XMPP-074 client-first full" "n,,n=user,r=fyko+d2lbbFgONRv9qkxdawL" full)
    (let-values (((server-first combined) (scram-server-first #f (string-append cn sn)
                                                             salt iterations)))
      (test-equal "TC-XMPP-074 server-first"
                  "r=fyko+d2lbbFgONRv9qkxdawL3rfcNHYJY1ZVvWVs7j,s=QSXCR+Q6sek8bf92,i=4096"
                  server-first)
      (let-values (((final-wo final-msg expected-sig)
                    (scram-client-final algorithm "pencil" salt iterations
                                        bare server-first #f)))
        (test-equal "TC-XMPP-074 ClientProof"
                    "c=biws,r=fyko+d2lbbFgONRv9qkxdawL3rfcNHYJY1ZVvWVs7j,p=v0X8v3Bz2T0CJGbJQyF0X+HI4Ts="
                    final-msg)
        (test-equal "TC-XMPP-074 ServerSignature"
                    "rmF9pqV8S7suAoZWja4dJRkFsKQ="
                    (base64-encode expected-sig))
        (let ((am (string-append bare "," server-first "," final-wo)))
          (test-equal "TC-XMPP-074 verify-stored-key" #t
                      (verify-stored-key stored-key
                        (scram-client-proof final-msg)
                        am algorithm))
          (test-equal "TC-XMPP-074 server-final"
                      "v=rmF9pqV8S7suAoZWja4dJRkFsKQ="
                      (scram-server-final server-key am algorithm))
          ;; TC-XMPP-077 错误 proof 拒绝
          (test-equal "TC-XMPP-077 wrong proof" #f
                      (verify-stored-key stored-key
                        "AAAAAAAAAAAAAAAAAAAAAA==" am algorithm)))))))

;; ---- TC-XMPP-075 RFC 7677 §3 SHA-256 全流程向量 ----
(let* ((algorithm "SCRAM-SHA-256")
       (salt "W22ZaJ0SNY7soEsUEjb6gQ==")
       (iterations 4096)
       (salted (crypto-pbkdf2-hmac 'sha256 "pencil" (base64-decode salt) iterations 32))
       (client-key (crypto-hmac 'sha256 salted (string->utf8 "Client Key")))
       (stored-key (base64-encode (crypto-digest 'sha256 client-key)))
       (server-key (base64-encode (crypto-hmac 'sha256 salted (string->utf8 "Server Key"))))
       (cn "rOprNGfwEbeRWgbNEkqO")
       (sn "%hvYDpWUa2RaTCAfuxFIlj)hNlF$k0"))
  (let-values (((bare full) (scram-client-first "user" cn)))
    (let-values (((sf combined) (scram-server-first #f (string-append cn sn)
                                                    salt iterations)))
      (let-values (((final-wo final-msg expected-sig)
                    (scram-client-final algorithm "pencil" salt iterations
                                        bare sf #f)))
        (test-equal "TC-XMPP-075 ClientProof"
                    "c=biws,r=rOprNGfwEbeRWgbNEkqO%hvYDpWUa2RaTCAfuxFIlj)hNlF$k0,p=dHzbZapWIk4jUhN+Ute9ytag9zjfMHgsqmmiz7AndVQ="
                    final-msg)
        (let ((am (string-append bare "," sf "," final-wo)))
          (test-equal "TC-XMPP-075 ServerSignature"
                      "6rriTRBi23WpRR/wtup+mMhUZUn/dB5nLTJRsjl95G4="
                      (base64-encode expected-sig))
          (test-equal "TC-XMPP-075 server-final"
                      "v=6rriTRBi23WpRR/wtup+mMhUZUn/dB5nLTJRsjl95G4="
                      (scram-server-final server-key am algorithm)))))))

;; ---- TC-XMPP-076 用户名转义 ----
(test-equal "TC-XMPP-076 escape" "a=2Cb=3D" (scram-username-escape "a,b="))
(test-equal "TC-XMPP-076 unescape" "a,b=" (scram-username-unescape "a=2Cb=3D"))
(let ((cond (test-caught (lambda () (scram-username-unescape "a=2")))))
  (test-assert "TC-XMPP-076 invalid escape rejected" (error-object? cond)))

;; ---- TC-XMPP-078 通道绑定 c= ----
(let* ((cb (crypto-digest 'sha256 (string->utf8 "test-cert-der")))
       (cbind (string-append "n,,ssl-server-end-point="
                             (base64-encode cb)))
       (expected "c=biwsc3NsLXNlcnZlci1lbmQtcG9pbnQ9QU1PRTV3MXdqVkhJS2tMTlVBRytZRTAzVHNaN1FRZEZwdFoxcHJRSERTOD0="))
  (test-equal "TC-XMPP-078 c= value"
              expected
              (string-append "c=" (base64-encode (string->utf8 cbind)))))

;; ---- TC-E2E-021 / TC-XMPP-077 有状态服务端步骤机（含重放 nonce 检测）----
(let* ((algorithm "SCRAM-SHA-256")
       (salt "W22ZaJ0SNY7soEsUEjb6gQ==")
       (iterations 4096)
       (salted (crypto-pbkdf2-hmac 'sha256 "pencil" (base64-decode salt) iterations 32))
       (stored-key (base64-encode (crypto-digest 'sha256
                                    (crypto-hmac 'sha256 salted (string->utf8 "Client Key")))))
       (server-key (base64-encode (crypto-hmac 'sha256 salted (string->utf8 "Server Key"))))
       (srv (make-scram-server algorithm stored-key server-key salt iterations
                               "%hvYDpWUa2RaTCAfuxFIlj)hNlF$k0"))
       (cn "rOprNGfwEbeRWgbNEkqO")
       (c1 (string-append "n,,n=user,r=" cn)))
  (let-values (((st1 resp1) (scram-server-step srv (base64-encode (string->utf8 c1)))))
    (test-equal "TC-E2E-021 server-first challenge" 'challenge st1)
    (test-assert "TC-E2E-021 challenge has server nonce"
                 (string-contains (utf8->string (base64-decode (caddr resp1)))
                                  "%hvYDpWUa2RaTCAfuxFIlj)hNlF$k0"))
    (let* ((sf (utf8->string (base64-decode (caddr resp1))))
           (bare (scram-first-bare c1))
           (vals (call-with-values
                   (lambda ()
                     (scram-client-final algorithm "pencil" salt iterations bare sf #f))
                   list))
           (final-msg (cadr vals))
           (expected-sig (base64-encode (caddr vals))))
      (let-values (((st2 resp2)
                    (scram-server-step srv (base64-encode (string->utf8 final-msg)))))
        (test-equal "TC-E2E-021 success" 'success st2)
        (test-equal "TC-E2E-021 ServerSignature v=" (string-append "v=" expected-sig)
                    (utf8->string (base64-decode (caddr resp2)))))))
  ;; 同一 nonce 重放：抛 nonce-replay
  (let ((cond (test-caught
                (lambda ()
                  (scram-server-step srv (base64-encode (string->utf8 c1)))))))
    (test-assert "TC-XMPP-077 nonce-replay" (and cond (error-object? cond)))))


;; ---- SCRAM-SHA-256-PLUS 通道绑定（RFC 5929 / 9266）----
(for-each
  (lambda (cb-spec)
    (let* ((algorithm "SCRAM-SHA-256-PLUS")
           (salt "W22ZaJ0SNY7soEsUEjb6gQ==")
           (iterations 4096)
           (salted (crypto-pbkdf2-hmac 'sha256 "pencil" (base64-decode salt) iterations 32))
           (stored-key (base64-encode (crypto-digest 'sha256
                                        (crypto-hmac 'sha256 salted (string->utf8 "Client Key")))))
           (server-key (base64-encode (crypto-hmac 'sha256 salted (string->utf8 "Server Key"))))
           (cb (cons (car cb-spec) (crypto-digest 'sha256 (string->utf8 "peer-cert-der"))))
           (cn "rOprNGfwEbeRWgbNEkqO")
           (sn "%hvYDpWUa2RaTCAfuxFIlj)hNlF$k0")
           (c1 (string-append (cbind-gs2 cb) (car (call-with-values
                                           (lambda () (scram-client-first "user" cn))
                                           list))))
           (srv (make-scram-server algorithm stored-key server-key salt iterations sn cb)))
      (let-values (((st1 resp1) (scram-server-step srv
                                  (base64-encode (string->utf8 c1)))))
        (test-equal (string-append "TC-XMPP-078 PLUS challenge " (symbol->string (car cb-spec)))
                    'challenge st1)
        (let* ((sf (utf8->string (base64-decode (caddr resp1))))
               (bare (scram-first-bare c1))
               (vals (call-with-values
                       (lambda ()
                         (scram-client-final algorithm "pencil" salt iterations bare sf cb))
                       list))
               (final-msg (cadr vals))
               (expected-sig (base64-encode (caddr vals))))
          (test-assert (string-append "TC-XMPP-078 c= header " (symbol->string (car cb-spec)))
                       (string-contains final-msg
                         (string-append "c=" (base64-encode
                                              (string->utf8 (cbind-expr cb))))))
          (let-values (((st2 resp2) (scram-server-step srv
                                      (base64-encode (string->utf8 final-msg)))))
            (test-equal (string-append "TC-XMPP-078 PLUS success " (symbol->string (car cb-spec)))
                        'success st2)
            (test-equal (string-append "TC-XMPP-078 PLUS v= " (symbol->string (car cb-spec)))
                        (string-append "v=" expected-sig)
                        (utf8->string (base64-decode (caddr resp2)))))))))
  '((tls-server-end-point . #t) (tls-exporter . #t)))

;; 伪造 CB 值：服务端拒绝
(let* ((algorithm "SCRAM-SHA-256-PLUS")
       (salt "W22ZaJ0SNY7soEsUEjb6gQ==")
       (iterations 4096)
       (salted (crypto-pbkdf2-hmac 'sha256 "pencil" (base64-decode salt) iterations 32))
       (stored-key (base64-encode (crypto-digest 'sha256
                                    (crypto-hmac 'sha256 salted (string->utf8 "Client Key")))))
       (server-key (base64-encode (crypto-hmac 'sha256 salted (string->utf8 "Server Key"))))
       (cb (cons 'tls-server-end-point (crypto-digest 'sha256 (string->utf8 "real-cert"))))
       (cn "rOprNGfwEbeRWgbNEkqO")
       (sn "%hvYDpWUa2RaTCAfuxFIlj)hNlF$k0")
       (c1 (string-append (cbind-gs2 cb) (car (call-with-values
                                       (lambda () (scram-client-first "user" cn))
                                       list))))
       (srv (make-scram-server algorithm stored-key server-key salt iterations sn cb)))
  (let-values (((st1 resp1) (scram-server-step srv
                              (base64-encode (string->utf8 c1)))))
    (let* ((sf (utf8->string (base64-decode (caddr resp1))))
           (bare (scram-first-bare c1))
           (vals (call-with-values
                   (lambda ()
                     (scram-client-final algorithm "pencil" salt iterations bare sf
                       (cons 'tls-server-end-point
                         (crypto-digest 'sha256 (string->utf8 "forged-cert")))))
                   list))
           (final-msg (cadr vals)))
      (let-values (((st2 _resp2) (scram-server-step srv
                                   (base64-encode (string->utf8 final-msg)))))
        (test-equal "TC-ENC-015 forged CB rejected" 'failure st2)))))

(test-end "xmpp-scram")
