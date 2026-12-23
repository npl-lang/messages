(import (scheme base)
        (npl test)
        (npl string)
        (xmpp errors)
        (xmpp serializer))

(test-begin "xmpp-errors-full")

;; TC-XMPP-063 22 条 stanza 条件与类型全表
(test-equal "TC-XMPP-063 count" 22 (length stanza-conditions))
(for-each
  (lambda (p)
    (let* ((c (car p))
           (want-type (cdr p))
           (xml (utf8->string (serialize-stanza
                                (stanza-error '(message (@ (id "m1"))) c want-type)))))
      (test-assert (string-append "TC-XMPP-063 condition " (symbol->string c))
                   (and (string-contains xml (string-append "<" (symbol->string c) " xmlns='urn:ietf:params:xml:ns:xmpp-stanzas'/>"))
                        (string-contains xml (string-append "type='" (symbol->string want-type) "'"))
                        (string-contains xml "id='m1'")))))
  stanza-conditions)

;; TC-XMPP-064 流错误条件全表（RFC 6120 §4.9.3 25 条）
(test-equal "TC-XMPP-064 count" 25 (length stream-conditions))
(for-each
  (lambda (c)
    (let ((xml (utf8->string (serialize-stanza (stream-error c)))))
      (test-assert (string-append "TC-XMPP-064 stream " (symbol->string c))
                   (string-contains xml
                     (string-append "<" (symbol->string c)
                                    " xmlns='urn:ietf:params:xml:ns:xmpp-streams'/>")))))
  stream-conditions)

;; TC-XMPP-065 未知条件归一
(let ((xml (utf8->string (serialize-stanza (stanza-error '(iq) 'bogus 'cancel)))))
  (test-assert "TC-XMPP-065 stanza undefined-condition"
               (string-contains xml "<undefined-condition"))
  (test-assert "TC-XMPP-065 cancel type" (string-contains xml "type='cancel'")))
(let ((xml (utf8->string (serialize-stanza (stream-error 'bogus)))))
  (test-assert "TC-XMPP-065 stream undefined-condition"
               (string-contains xml "<undefined-condition")))

;; TC-XMPP-066 全部 22 条 HTTP-like 码在 400..599
(for-each
  (lambda (p)
    (let ((code (condition->http-like (car p))))
      (test-assert (string-append "TC-XMPP-066 " (symbol->string (car p)))
                   (and (integer? code) (>= code 400) (<= code 599)))))
  stanza-conditions)

(test-end "xmpp-errors-full")
