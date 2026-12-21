(import (scheme base)
        (npl test)
        (npl binary)
        (npl string)
        (xmpp stanza)
        (xmpp errors)
        (xmpp serializer))

(test-begin "xmpp-stanza-errors")

;; TC-XMPP-024 make-message + validate
(let ((s (make-message '(#f "bob@localhost" "chat" "m1")
                       (list 'body "hi"))))
  (test-equal "TC-XMPP-024 valid" #t (validate-stanza s))
  (test-equal "TC-XMPP-024 to" "bob@localhost" (stanza-to s))
  (test-equal "TC-XMPP-024 type" "chat" (stanza-type s))
  (test-equal "TC-XMPP-024 id" "m1" (stanza-id s)))

;; TC-XMPP-025 iq/presence
(test-equal "TC-XMPP-025 iq valid" #t (validate-stanza (make-iq '(#f #f "set" #f))))
(test-equal "TC-XMPP-025 iq type" "set" (stanza-type (make-iq '(#f #f "set" #f))))
(test-equal "TC-XMPP-025 presence valid" #t (validate-stanza (make-presence '(#f #f #f #f))))

;; TC-XMPP-026 非法
(test-equal "TC-XMPP-026 foo invalid" #f (validate-stanza (list 'foo)))
(test-equal "TC-XMPP-026 bogus iq" #f (validate-stanza (make-iq '(#f #f "bogus" #f))))

;; TC-XMPP-027 lang
(test-equal "TC-XMPP-027 lang" "zh" (stanza-lang (make-message '(#f #f #f #f "zh"))))
(test-equal "TC-XMPP-027 no lang" #f (stanza-lang (make-message '(#f #f #f #f))))

;; TC-XMPP-028 缺 id 不生成
(test-equal "TC-XMPP-028 no id" #f (stanza-id (make-iq '(#f #f "get" #f))))

;; TC-XMPP-029 默认命名空间（构造的 stanza 无 xmlns 属性，命名空间由流头 jabber:client 提供）
(test-equal "TC-XMPP-029 message tag" 'message (car (make-message '(#f #f #f #f))))

;; TC-XMPP-030 stanza-error 结构
(let* ((orig (make-message '("alice@localhost" "bob@localhost" "chat" "m1")))
       (err (stanza-error orig 'bad-request 'modify))
       (out (utf8->string (serialize-stanza err))))
  (test-assert "TC-XMPP-030 error type" (string-contains out "type='modify'"))
  (test-assert "TC-XMPP-030 condition ns"
               (string-contains out "bad-request"))
  (test-assert "TC-XMPP-030 keeps id" (string-contains out "id='m1'")))

;; TC-XMPP-031 六个条件类型映射
(let ((pairs '((bad-request . modify) (conflict . cancel) (not-authorized . auth)
               (service-unavailable . cancel) (item-not-found . cancel)
               (recipient-unavailable . wait))))
  (for-each
    (lambda (p)
      (let ((out (utf8->string (serialize-stanza
                                 (stanza-error (make-iq '(#f #f #f #f))
                                               (car p) (cdr p))))))
        (test-assert (string-append "TC-XMPP-031 " (symbol->string (car p)))
                     (string-contains out (symbol->string (car p))))))
    pairs))

;; TC-XMPP-032 stream-error
(let ((out (utf8->string (serialize-stanza (stream-error 'policy-violation)))))
  (test-assert "TC-XMPP-032 stream error" (string-contains out "policy-violation")))

;; TC-XMPP-033 text 参数
(let ((out (utf8->string (serialize-stanza
                           (stanza-error (make-message '(#f #f #f #f))
                                         'bad-request 'modify "a&b")))))
  (test-assert "TC-XMPP-033 text escaped" (string-contains out "a&amp;b")))

;; TC-XMPP-034 http-like
(test-equal "TC-XMPP-034 bad-request" 400 (condition->http-like 'bad-request))
(test-equal "TC-XMPP-034 service-unavailable" 503 (condition->http-like 'service-unavailable))

;; TC-XMPP-035 未知条件归一
(let ((out (utf8->string (serialize-stanza
                           (stanza-error (make-iq '(#f #f #f #f)) 'bogus 'cancel)))))
  (test-assert "TC-XMPP-035 normalized" (string-contains out "undefined-condition")))

(test-end "xmpp-stanza-errors")
