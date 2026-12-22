(import (scheme base)
        (npl test)
        (npl binary)
        (npl string)
        (xmpp stream-features)
        (xmpp sasl)
        (xmpp bind)
        (xmpp serializer))

(test-begin "xmpp-features-sasl-bind")

;; TC-XMPP-036..039 stream features
(let ((f (features-for '() 'pre-tls)))
  (test-equal "TC-XMPP-036 pre-tls tag" 'stream:features (car f))
  (test-assert "TC-XMPP-036 has mechanisms" (pair? (cadr f))))
(let ((f (features-for '() 'post-sasl)))
  (test-assert "TC-XMPP-037 has bind" (pair? (cadr f))))
(test-equal "TC-XMPP-038 post-bind empty" '(stream:features) (features-for '() 'post-bind))
(let ((cond (test-caught (lambda () (features-for '() 'bogus)))))
  (test-assert "TC-XMPP-039 unknown phase" (error-object? cond)))

;; TC-XMPP-040 advertise
(let ((out (utf8->string (serialize-stanza (advertise-sasl)))))
  (test-assert "TC-XMPP-040 PLAIN" (string-contains out "PLAIN")))

;; TC-XMPP-041 PLAIN 解码
(let ((r (call-with-values
           (lambda () (sasl-step "PLAIN" "AGFsaWNlAHMzY3JldA==" (lambda (u p) #t)))
           (lambda (ok resp) (list ok resp)))))
  (test-equal "TC-XMPP-041 step ok" #t (car r)))

;; TC-XMPP-042 无 NUL 分隔
(let ((r (call-with-values
           (lambda () (sasl-step "PLAIN" (base64-encode (string->utf8 "alicepass"))
                                 (lambda (u p) #t)))
           (lambda (ok resp) ok))))
  (test-equal "TC-XMPP-042 no nul" #f r))

;; TC-XMPP-043 未知机制
(test-equal "TC-XMPP-043 unknown mech" #f (sasl-select "FOO"))

;; TC-XMPP-044/045 正确/错误口令
(let ((r (call-with-values
           (lambda () (sasl-step "PLAIN" "AGFsaWNlAHMzY3JldA=="
                                 (lambda (u p) (and (string=? u "alice") (string=? p "s3cret")))))
           (lambda (ok resp) ok))))
  (test-equal "TC-XMPP-044 correct password" #t r))
(let ((r (call-with-values
           (lambda () (sasl-step "PLAIN" "AGFsaWNlAHMzY3JldA==" (lambda (u p) #f)))
           (lambda (ok resp) ok))))
  (test-equal "TC-XMPP-045 wrong password" #f r))

;; TC-XMPP-046 plain-allowed?
(test-equal "TC-XMPP-046 no allow" #f (plain-allowed? '((allow-plaintext . #f) (xmpp-host . "0.0.0.0"))))
(test-equal "TC-XMPP-046 loopback allow" #t (plain-allowed? '((allow-plaintext . #t) (xmpp-host . "127.0.0.1"))))

;; TC-XMPP-047 bind-result
(let ((out (utf8->string (serialize-stanza (bind-result "alice@localhost/phone")))))
  (test-assert "TC-XMPP-047 jid" (string-contains out "alice@localhost/phone")))
;; 通用客户端按 id 匹配 IQ 结果：bind-result 必须回显 id
(let ((out (utf8->string (serialize-stanza (bind-result "alice@localhost/phone" "bind1")))))
  (test-assert "TC-XMPP-047 id echoed" (string-contains out "id='bind1'")))

;; TC-XMPP-048 choose-resource 生成 UUID v7
(let ((r (choose-resource)))
  (test-equal "TC-XMPP-048 uuid v7" #t (and (= (string-length r) 36) (char=? (string-ref r 14) #\7))))

;; TC-XMPP-049 bind-error conflict
(let ((out (utf8->string (serialize-stanza (bind-error "reject")))))
  (test-assert "TC-XMPP-049 conflict" (string-contains out "conflict")))

;; TC-XMPP-051 空 resource
(test-equal "TC-XMPP-051 empty resource" 'bad-request (bind-request ""))

(test-end "xmpp-features-sasl-bind")
