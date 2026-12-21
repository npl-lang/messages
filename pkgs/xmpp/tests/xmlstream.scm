(import (scheme base)
        (scheme cxr)
        (npl test)
        (npl string)
        (xmpp xmlstream))

(test-begin "xmpp-xmlstream")

(define (feed-str! p s) (feed! p (string->utf8 s)))
(define (feed-bytes! p s)
  (let ((bv (string->utf8 s)))
    (let loop ((i 0))
      (when (< i (bytevector-length bv))
        (feed! p (bytevector-copy bv i (+ i 1)))
        (loop (+ i 1))))))
(define (cond-of thunk)
  (let ((e (test-caught thunk)))
    (if (xmpp-stream-error? e) (xmpp-stream-error-condition e) e)))
(define (assert-cond name expected thunk)
  (test-equal name expected (cond-of thunk)))

(define header
  "<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>")

;; TC-XMPP-001 合法流头
(let ((p (make-stream-parser)))
  (feed-str! p header)
  (test-equal "TC-XMPP-001 to" "localhost" (stream-to p))
  (test-equal "TC-XMPP-001 version" "1.0" (stream-version p))
  (test-equal "TC-XMPP-001 xmlns" "jabber:client" (stream-xmlns p))
  (let ((id (stream-id p)))
    (test-equal "TC-XMPP-001 id string" #t (string? id))
    (test-equal "TC-XMPP-001 id v7" #t (and (= (string-length id) 36)
                                             (char=? (string-ref id 14) #\7)))))

;; TC-XMPP-002/003/004 流头错误
(assert-cond "TC-XMPP-002 no version" 'bad-format
             (lambda () (feed-str! (make-stream-parser)
                                   "<stream:stream to='localhost' xmlns='jabber:client'>")))
(assert-cond "TC-XMPP-003 wrong host" 'host-unknown
             (lambda () (feed-str! (make-stream-parser)
                                   "<stream:stream to='other.org' version='1.0' xmlns='jabber:client'>")))
(assert-cond "TC-XMPP-004 wrong ns" 'invalid-namespace
             (lambda () (feed-str! (make-stream-parser)
                                   "<stream:stream to='localhost' version='1.0' xmlns='wrong'>")))

;; TC-XMPP-005 逐字节 vs 整块
(define (fresh) (let ((p (make-stream-parser))) (feed-str! p header) p))
(let ((stanza "<message to='bob@localhost' type='chat' id='m1'><body>hello</body></message>"))
  (let ((p1 (fresh)))
    (feed-str! p1 stanza)
    (let ((whole (next-stanza p1)))
      (test-equal "TC-XMPP-005 whole parsed" #t (pair? whole))
      (let ((p2 (fresh)))
        (feed-bytes! p2 stanza)
        (test-equal "TC-XMPP-005 byte-by-byte equals whole" whole (next-stanza p2))))))

;; TC-XMPP-006/007 禁 DTD/注释/PI
(assert-cond "TC-XMPP-006 dtd" 'dtd-forbidden
             (lambda () (feed-str! (make-stream-parser) "<!DOCTYPE x>")))
(assert-cond "TC-XMPP-007 comment" 'comment-forbidden
             (lambda () (feed-str! (make-stream-parser) "<!-- x -->")))
(assert-cond "TC-XMPP-007 pi" 'pi-forbidden
             (lambda () (feed-str! (make-stream-parser) "<?pi x?>")))

;; TC-XMPP-008 深度
(define (repeat-str n s) (let loop ((i 0) (o "")) (if (= i n) o (loop (+ i 1) (string-append o s)))))
(define (deep n) (string-append (repeat-str n "<a>") "x" (repeat-str n "</a>")))
(assert-cond "TC-XMPP-008 depth 33" 'depth-limit (lambda () (feed-str! (fresh) (deep 33))))
(let ((p (fresh)))
  (feed-str! p (deep 32))
  (test-equal "TC-XMPP-008 depth 32 ok" #t (pair? (next-stanza p))))

;; TC-XMPP-009 大小
(assert-cond "TC-XMPP-009 65KiB" 'stanza-too-large
             (lambda () (feed-str! (fresh)
                                   (string-append "<body>" (repeat-str 66547 "a") "</body>"))))
(let ((p (fresh)))
  (feed-str! p (string-append "<body>" (repeat-str 65523 "a") "</body>"))
  (test-equal "TC-XMPP-009 65536 ok" #t (pair? (next-stanza p))))

;; TC-XMPP-010 属性数
(define (attrs-elem n)
  (let loop ((i 0) (o "<x"))
    (if (= i n) (string-append o "/>")
        (loop (+ i 1) (string-append o " a" (number->string i) "='v'")))))
(assert-cond "TC-XMPP-010 65 attrs" 'attr-limit (lambda () (feed-str! (fresh) (attrs-elem 65))))
(let ((p (fresh)))
  (feed-str! p (attrs-elem 64))
  (test-equal "TC-XMPP-010 64 attrs ok" #t (pair? (next-stanza p))))

;; TC-XMPP-011 UTF-8
(assert-cond "TC-XMPP-011 0xFF" 'invalid-utf8 (lambda () (feed! (make-stream-parser) #u8(#xFF))))
(assert-cond "TC-XMPP-011 incomplete" 'invalid-utf8 (lambda () (feed! (make-stream-parser) #u8(#xE4 #xB8))))

;; TC-XMPP-012 reset
(let ((p (fresh)))
  (feed-str! p "<message to='bob@localhost'><body>old</body></message>")
  (test-equal "TC-XMPP-012 stanza before" #t (pair? (next-stanza p)))
  (let ((id (stream-id p)))
    (reset-parser! p)
    (test-equal "TC-XMPP-012 id kept" id (stream-id p))
    (test-equal "TC-XMPP-012 next after reset" #f (next-stanza p))))

(test-end "xmpp-xmlstream")
