(import (scheme base)
        (npl test)
        (xmpp jid))

(test-begin "xmpp-jid")

;; TC-XMPP-018 ASCII 大小写归一
(test-equal "TC-XMPP-018 normalized" "user@example.com/Resource"
            (jid->string (string->jid "User@Example.COM/Resource")))

;; TC-XMPP-019 resource 大小写保留
(test-equal "TC-XMPP-019 resource case-sensitive" #f
            (jid=? (string->jid "user@example.com/romeo")
                   (string->jid "user@example.com/Romeo")))

;; TC-XMPP-020 各访问器
(let ((j (string->jid "alice@example.com/res")))
  (test-equal "TC-XMPP-020 bare" "alice@example.com" (jid-bare j))
  (test-equal "TC-XMPP-020 full" "alice@example.com/res" (jid-full j))
  (test-equal "TC-XMPP-020 domain" "example.com" (jid-domain j))
  (test-equal "TC-XMPP-020 localpart" "alice" (jid-localpart j))
  (test-equal "TC-XMPP-020 resource" "res" (jid-resource j)))

;; TC-XMPP-021 非法
(test-equal "TC-XMPP-021 space localpart" #f (valid-jid? "a b@example.com"))
(test-equal "TC-XMPP-021 empty label" #f (valid-domain? "a..b"))
(test-equal "TC-XMPP-021 long domain" #f (valid-domain? (make-string 256 #\a)))

;; TC-XMPP-022 大小写归一相等
(test-equal "TC-XMPP-022 equal normalized" #t
            (jid=? (string->jid "User@EXAMPLE.COM")
                   (string->jid "user@example.com")))

;; TC-XMPP-023 resource 含 & 序列化转义（由 serializer 负责，这里确认 resource 保留）
(let ((j (string->jid "user@example.com/a&b")))
  (test-equal "TC-XMPP-023 resource kept" "a&b" (jid-resource j)))

(test-end "xmpp-jid")
