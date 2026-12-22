(import (scheme base)
        (npl test)
        (xmpp xmlstream))

(test-begin "xmpp-security-vectors")

(define (cond-of thunk)
  (let ((e (test-caught thunk)))
    (if (xmpp-stream-error? e) (xmpp-stream-error-condition e) e)))
(define (assert-cond name expected thunk)
  (test-equal name expected (cond-of thunk)))
(define (repeat-str n s) (let loop ((i 0) (o "")) (if (= i n) o (loop (+ i 1) (string-append o s)))))
(define (attrs-elem n)
  (let loop ((i 0) (o "<x"))
    (if (= i n) (string-append o "/>")
        (loop (+ i 1) (string-append o " a" (number->string i) "='v'")))))
(define (deep n) (string-append (repeat-str n "<a>") "x" (repeat-str n "</a>")))
(define (fresh)
  (let ((p (make-stream-parser)))
    (feed! p (string->utf8 "<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>"))
    p))

;; TC-S-001 DTD + ENTITY
(assert-cond "TC-S-001 dtd entity" 'dtd-forbidden
             (lambda () (feed! (fresh) (string->utf8 "<!DOCTYPE x [<!ENTITY a \"b\">]>"))))

;; TC-S-002 十亿笑式实体展开（DTD 在根节点前即拒绝，不展开）
(assert-cond "TC-S-002 billion laughs" 'dtd-forbidden
             (lambda ()
               (feed! (fresh)
                 (string->utf8
                   "<!DOCTYPE lolz [<!ENTITY lol \"lol\"><!ENTITY lol2 \"&lol;&lol;&lol;&lol;\">]>"))))

;; TC-S-003 注释与 PI
(assert-cond "TC-S-003 comment" 'comment-forbidden
             (lambda () (feed! (fresh) (string->utf8 "<!-- x -->"))))
(assert-cond "TC-S-003 pi" 'pi-forbidden
             (lambda () (feed! (fresh) (string->utf8 "<?pi x?>"))))

;; TC-S-004 深度 33 / 属性 65
(assert-cond "TC-S-004 depth" 'depth-limit
             (lambda () (feed! (fresh) (string->utf8 (deep 33)))))
(assert-cond "TC-S-004 attrs" 'attr-limit
             (lambda () (feed! (fresh) (string->utf8 (attrs-elem 65)))))

;; TC-S-005 65 KiB
(assert-cond "TC-S-005 size" 'stanza-too-large
             (lambda ()
               (feed! (fresh)
                 (string->utf8 (string-append "<body>" (make-string 66547 #\a) "</body>")))))

;; TC-S-006 0xFF / 截断 UTF-8
(assert-cond "TC-S-006 0xFF" 'invalid-utf8 (lambda () (feed! (fresh) #u8(#xFF))))
(assert-cond "TC-S-006 truncated utf8" 'invalid-utf8
             (lambda () (feed! (fresh) #u8(#xE4 #xB8))))

;; TC-S-007 1000 条畸形流回放：0 个未捕获异常
(test-equal "TC-S-007 no uncaught exceptions" 1000
            (let ((payloads (list "<!DOCTYPE x>" "<!-- x -->" (deep 33)
                                  (attrs-elem 65)
                                  (string-append "<body>"
                                                 (make-string 66547 #\a)
                                                 "</body>"))))
              (let loop ((i 0) (ok 0))
                (if (= i 1000)
                    ok
                    (let ((p (fresh))
                          (bad (list-ref payloads (remainder i 5))))
                      (let ((cond (test-caught (lambda () (feed! p (string->utf8 bad))))))
                        (loop (+ i 1) (+ ok (if (xmpp-stream-error? cond) 1 0)))))))))

(test-end "xmpp-security-vectors")
