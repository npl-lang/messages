(import (scheme base)
        (npl test)
        (npl binary)
        (npl string)
        (xmpp xmlstream)
        (xmpp serializer))

(test-begin "xmpp-serializer")

(define (sxml->str s) (utf8->string (serialize-stanza s)))

;; TC-XMPP-013 属性顺序 from,to,type,id,xml:lang
(let ((s '(message (@ (id . "m1") (to . "bob@localhost") (type . "chat")
                      (from . "alice@localhost") (xml:lang . "zh"))
                   "hi")))
  (let ((out (sxml->str s)))
    (test-assert "TC-XMPP-013 attr order"
                 (string-contains out "from='alice@localhost' to='bob@localhost' type='chat' id='m1' xml:lang='zh'"))
    (test-assert "TC-XMPP-013 no BOM" (not (string-prefix? (string (integer->char #xFEFF)) out)))))

;; TC-XMPP-014 转义
(let ((out (sxml->str '(body "a&b<c>d\"e'f"))))
  (test-equal "TC-XMPP-014 escape" "<body>a&amp;b&lt;c&gt;d&quot;e&apos;f</body>" out))

;; TC-XMPP-015 往返：序列化再 feed! 解析，SXML 等价
(let* ((s '(message (@ (to . "bob@localhost") (type . "chat") (id . "m1"))
                    (body "hello world")))
       (p (make-stream-parser)))
  (feed! p (string->utf8 "<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>"))
  (feed! p (serialize-stanza s))
  (let ((parsed (next-stanza p)))
    (test-equal "TC-XMPP-015 roundtrip tag" 'message (car parsed))
    (test-equal "TC-XMPP-015 roundtrip body" "hello world"
                (cadr (car (cddr parsed))))))

;; TC-XMPP-016 stream-header / stream-close
(let ((h (utf8->string (stream-header "localhost"))))
  (test-assert "TC-XMPP-016 header xmlns:stream"
               (string-contains h "xmlns:stream='http://etherx.jabber.org/streams'"))
  (test-assert "TC-XMPP-016 header version" (string-contains h "version='1.0'")))
(test-equal "TC-XMPP-016 close" "</stream:stream>"
            (utf8->string (stream-close)))

;; TC-XMPP-017 确定性
(let ((s '(message (@ (to . "bob@localhost") (type . "chat")) (body "hi"))))
  (test-equal "TC-XMPP-017 deterministic" (serialize-stanza s) (serialize-stanza s)))

(test-end "xmpp-serializer")
