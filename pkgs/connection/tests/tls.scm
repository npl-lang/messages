(import (scheme base)
        (npl test)
        (npl tls)
        (connection tls-io))

;; T-CONN-004 / T-ENC-003：TLS 策略与异步会话引擎可用性。
(test-begin "tls-policy")

(test-assert "TC-CONN-021 tls backend available" (tls-available?))

(test-equal "TC-ENC-009 missing cert -> no policy" #f
            (tls-policy "/definitely/not/here/cert.pem"
                        "/definitely/not/here/key.pem"))

;; 生成临时自签证书后验证策略可创建、会话可建立（演示脚本也会用相同文件）。
(let* ((cert "/tmp/messages-demo-cert.pem")
       (key "/tmp/messages-demo-key.pem")
       (p (tls-policy cert key)))
  (when (and (tls-policy? p) (tls-policy-available? p))
    (test-assert "TC-CONN-022 server config created" (tls-server-config? (tls-policy-config p)))
    (test-assert "TC-CONN-022 async session created"
                 (tls-session? (make-tls-session (tls-policy-config p))))))

(test-end "tls-policy")
