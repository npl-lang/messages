(import (scheme base)
        (scheme process-context)
        (npl test)
        (npl crypto)
        (npl binary)
        (npl fs)
        (npl process)
        (npl tls)
        (npl uuid)
        (encryption channel-binding))

(test-begin "channel-binding")

;; TC-ENC-012 已知 DER 的 SHA-256
(let* ((der (string->utf8 "test-cert-der"))
       (hash (server-end-point der)))
  (test-equal "TC-ENC-012 sha256 der base64"
              "AMOE5w1wjVHIKkLNUAG+YE03TsZ7QQdFptZ1prQHDS8="
              (base64-encode hash))
  ;; TC-ENC-014 / TC-XMPP-078 c=base64("n,,ssl-server-end-point=<base64(cert hash)>")
  (test-equal "TC-ENC-014 SCRAM-PLUS cbind"
              "c=biwsc3NsLXNlcnZlci1lbmQtcG9pbnQ9QU1PRTV3MXdqVkhJS2tMTlVBRytZRTAzVHNaN1FRZEZwdFoxcHJRSERTOD0="
              (scram-plus-cbind "n,," hash))
  ;; TC-ENC-015 伪造 CB 值拒绝
  (test-equal "TC-ENC-015 forged cbind rejected" #f
              (cbind-matches? hash (crypto-digest 'sha256 (string->utf8 "forged"))))
  (test-equal "TC-ENC-015 matching cbind" #t
              (cbind-matches? hash hash)))

;; TC-ENC-013 真实 TLS 会话的 exporter 与 (npl tls) API 一致。
(let* ((tag (uuid->string (uuid-v4)))
       (tmp (or (get-environment-variable "TMPDIR") "/tmp"))
       (cert (string-append tmp "/messages-cb-" tag ".pem"))
       (key (string-append tmp "/messages-cb-" tag ".key"))
       (der (string-append tmp "/messages-cb-" tag ".der"))
       (cmd (string-append "openssl req -x509 -newkey rsa:2048 -nodes -sha256 "
                           "-keyout " key " -out " cert
                           " -subj '/CN=localhost' -days 1 >/dev/null 2>&1 && "
                           "openssl x509 -in " cert " -outform DER -out " der
                           " >/dev/null 2>&1"))
       (rc (run-process (list "sh" "-c" cmd) #f)))
  (if (= rc 0)
      (let* ((srv-cfg (make-tls-server-config 'certificate-chain cert
                                              'private-key key
                                              'min-version 'tls1.2))
             (cli-cfg (make-tls-config)))
        (tls-config-verify-set! cli-cfg #f)
        (let ((s-sess (make-tls-session srv-cfg))
              (c-sess (make-tls-session cli-cfg)))
          ;; 内存 BIO 双向握手：s <- c <- s 直到双方 'ok。
          (let ((buf (make-bytevector 16384)))
            (let loop ((round 0))
              (when (< round 32)
                (let ((c-state (tls-session-handshake! c-sess)))
                  (let ((n1 (tls-session-drain! c-sess buf)))
                    (when (> n1 0) (tls-session-feed! s-sess (bytevector-copy buf 0 n1))))
                  (let ((s-state (tls-session-handshake! s-sess)))
                    (let ((n2 (tls-session-drain! s-sess buf)))
                      (when (> n2 0) (tls-session-feed! c-sess (bytevector-copy buf 0 n2))))
                    (unless (and (eq? c-state 'ok) (eq? s-state 'ok))
                      (loop (+ round 1))))))))
          (test-equal "TC-ENC-013 handshake ok" 'ok
                      (tls-session-handshake! c-sess))
          (let ((exp (exporter c-sess))
                (upstream (tls-session-channel-binding c-sess 'tls-exporter)))
            (test-equal "TC-ENC-013 exporter matches upstream" #t
                        (equal? exp upstream))
            (test-equal "TC-ENC-013 exporter length" 32 (bytevector-length exp)))
          (let* ((der-bv (read-file-bytevector der))
                 (sep (server-end-point der-bv))
                 (upstream (tls-session-channel-binding c-sess 'tls-server-end-point)))
            (test-equal "TC-ENC-012 server-end-point matches TLS session" #t
                        (equal? sep upstream)))
          (tls-session-close! s-sess)
          (tls-session-close! c-sess))
        (tls-config-free! cli-cfg))
      (test-assert "openssl available" #f))
  (for-each (lambda (p) (when (fs-exists? p) (fs-delete-file p)))
            (list cert key der)))

(test-end "channel-binding")
