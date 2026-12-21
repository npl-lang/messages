(import (scheme base)
        (scheme cxr)
        (npl test)
        (npl string)
        (xmpp serializer)
        (session registry)
        (session outbound)
        (messaging router))

(test-begin "messaging-router")

(define (attr-of s name)
  (if (and (pair? s) (pair? (cadr s)) (eq? (caadr s) '@))
      (let loop ((xs (cdadr s)))
        (cond ((null? xs) #f)
              ((eq? (caar xs) name)
               (let ((d (cdar xs))) (if (pair? d) (car d) d)))
              (else (loop (cdr xs)))))
      #f))

(define (setup)
  (let ((reg (make-registry)))
    (register-session reg "alice@localhost/phone")
    (register-session reg "bob@localhost/laptop")
    reg))

;; TC-MSG-001 to 重写为 full JID
(let ((reg (setup))
      (q (make-outbound '((capacity . 10)))))
  (let ((bob-q (register-session reg "bob@localhost/laptop" q)))
    (route-message reg "alice@localhost/phone"
                   '(message (@ (to . "bob@localhost") (type . "chat") (id . "m1"))
                             (body "hello bob")))
    (let ((msg (dequeue-outbound bob-q)))
      (test-equal "TC-MSG-001 to rewritten" "bob@localhost/laptop" (attr-of msg 'to)))))

;; TC-MSG-002 from 强制改写
(let ((reg (setup))
      (q (make-outbound '((capacity . 10)))))
  (let ((bob-q (register-session reg "bob@localhost/laptop" q)))
    (route-message reg "alice@localhost/phone"
                   '(message (@ (from . "evil@localhost") (to . "bob@localhost"))
                             (body "hi")))
    (test-equal "TC-MSG-002 from overridden" "alice@localhost/phone"
                (attr-of (dequeue-outbound bob-q) 'from))))

;; TC-MSG-003 id 原样
(let ((reg (setup))
      (q (make-outbound '((capacity . 10)))))
  (let ((bob-q (register-session reg "bob@localhost/laptop" q)))
    (route-message reg "alice@localhost/phone"
                   '(message (@ (to . "bob@localhost") (id . "m1")) (body "x")))
    (test-equal "TC-MSG-003 id preserved" "m1" (attr-of (dequeue-outbound bob-q) 'id))))

;; TC-MSG-004/005 body 逐字节
(let ((reg (setup))
      (q (make-outbound '((capacity . 10)))))
  (let ((bob-q (register-session reg "bob@localhost/laptop" q)))
    (route-message reg "alice@localhost/phone"
                   '(message (@ (to . "bob@localhost")) (body "hello bob")))
    (route-message reg "alice@localhost/phone"
                   '(message (@ (to . "bob@localhost")) (body "你好，Bob 👋")))
    (test-equal "TC-MSG-004 body ascii" "hello bob"
                (cadr (car (cddr (dequeue-outbound bob-q)))))
    (test-equal "TC-MSG-005 body utf8" "你好，Bob 👋"
                (cadr (car (cddr (dequeue-outbound bob-q)))))))

;; TC-MSG-006 full JID 指定 / 不存在
(let ((reg (setup))
      (q (make-outbound '((capacity . 10)))))
  (let ((bob-q (register-session reg "bob@localhost/laptop" q)))
    (test-equal "TC-MSG-006 full jid ok" #t
                (route-message reg "alice@localhost/phone"
                               '(message (@ (to . "bob@localhost/laptop")) (body "x"))))
    (test-assert "TC-MSG-006 full jid missing"
                 (let ((r (route-message reg "alice@localhost/phone"
                                         '(message (@ (to . "bob@localhost/none")) (body "x")))))
                   (and (pair? r) (if (string-contains (utf8->string (serialize-stanza r)) "recipient-unavailable") #t #f))))))

;; TC-MSG-007 离线 recipient-unavailable
(let ((reg (setup)))
  (let ((r (route-message reg "alice@localhost/phone"
                          '(message (@ (to . "carol@localhost")) (body "x")))))
    (test-assert "TC-MSG-007 offline" (pair? r))))

;; TC-MSG-008 缺 to
(let ((reg (setup)))
  (let ((r (route-message reg "alice@localhost/phone" '(message (body "x")))))
    (test-assert "TC-MSG-008 no to" (pair? r))))

;; TC-MSG-009 FIFO
(let ((reg (setup))
      (q (make-outbound '((capacity . 10)))))
  (let ((bob-q (register-session reg "bob@localhost/laptop" q)))
    (let loop ((i 0))
      (when (< i 3)
        (route-message reg "alice@localhost/phone"
                       '(message (@ (to . "bob@localhost")) (body "x")))
        (loop (+ i 1))))
    (test-equal "TC-MSG-009 fifo count" 3 (queue-size bob-q))))

;; TC-MSG-010 队列满背压
(let ((reg (setup))
      (q (make-outbound '((capacity . 1)))))
  (let ((bob-q (register-session reg "bob@localhost/laptop" q)))
    (route-message reg "alice@localhost/phone" '(message (@ (to . "bob@localhost")) (body "1")))
    (test-equal "TC-MSG-010 full result" #t
                (route-message reg "alice@localhost/phone"
                               '(message (@ (to . "bob@localhost")) (body "2"))))))

(test-end "messaging-router")
