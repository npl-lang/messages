(import (scheme base)
        (npl test)
        (npl thread virtual)
        (session registry)
        (session outbound))

(test-begin "session-registry")

;; TC-SESS-001 注册一个
(let ((r (make-registry)))
  (register-session r "alice@localhost/phone")
  (test-equal "TC-SESS-001 one session" 1 (length (sessions-for-bare r "alice@localhost"))))

;; TC-SESS-002 两个资源
(let ((r (make-registry)))
  (register-session r "alice@localhost/phone")
  (register-session r "alice@localhost/laptop")
  (test-equal "TC-SESS-002 two sessions" 2 (length (sessions-for-bare r "alice@localhost"))))

;; TC-SESS-003/004 路由
(let ((r (make-registry)))
  (register-session r "alice@localhost/phone")
  (test-assert "TC-SESS-003 route found" (route-to-resource r "alice@localhost/phone"))
  (test-equal "TC-SESS-004 route missing" #f (route-to-resource r "alice@localhost/none")))

;; TC-SESS-005 注销
(let ((r (make-registry)))
  (register-session r "alice@localhost/phone")
  (unregister-session r "alice@localhost/phone")
  (unregister-session r "alice@localhost/phone")
  (test-equal "TC-SESS-005 empty after unregister" '() (sessions-for-bare r "alice@localhost")))

;; TC-SESS-006 并发注册 100 线程
(let ((r (make-registry))
      (threads '()))
  (let loop ((i 0))
    (when (< i 100)
      (let ((full (string-append "user" (number->string i) "@localhost/res")))
        (set! threads (cons (make-virtual-thread (lambda () (register-session r full))) threads)))
      (loop (+ i 1))))
  (for-each virtual-thread-start! threads)
  (for-each virtual-thread-join! threads)
  (test-equal "TC-SESS-006 all registered" 1
              (length (sessions-for-bare r "user42@localhost")))
  (test-equal "TC-SESS-006 all registered 2" 1
              (length (sessions-for-bare r "user99@localhost"))))

;; TC-SESS-007 队列满
(let ((q (make-outbound '((capacity . 2) (policy . reject)))))
  (test-equal "TC-SESS-007 enqueue1" #t (enqueue-outbound q "a"))
  (test-equal "TC-SESS-007 enqueue2" #t (enqueue-outbound q "b"))
  (test-equal "TC-SESS-007 enqueue3 rejected" #f (enqueue-outbound q "c"))
  (test-equal "TC-SESS-007 full" #t (queue-full? q)))

;; TC-SESS-008 FIFO
(let ((q (make-outbound '((capacity . 4)))))
  (enqueue-outbound q "a") (enqueue-outbound q "b")
  (test-equal "TC-SESS-008 fifo1" "a" (dequeue-outbound q))
  (test-equal "TC-SESS-008 fifo2" "b" (dequeue-outbound q)))

;; TC-SESS-009 drop-oldest
(let ((q (make-outbound '((capacity . 2) (policy . drop-oldest)))))
  (enqueue-outbound q "a") (enqueue-outbound q "b")
  (enqueue-outbound q "c")
  (test-equal "TC-SESS-009 oldest dropped" "b" (dequeue-outbound q))
  (test-equal "TC-SESS-009 new at tail" "c" (dequeue-outbound q)))

;; TC-SESS-010 空队列
(let ((q (make-outbound '((capacity . 2)))))
  (test-equal "TC-SESS-010 not full" #f (queue-full? q))
  (test-equal "TC-SESS-010 dequeue empty" #f (dequeue-outbound q)))

(test-end "session-registry")
