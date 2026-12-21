(import (scheme base)
        (scheme write)
        (npl test)
        (npl net)
        (npl string)
        (npl thread virtual)
        (connection wakeup))

(test-begin "connection-wakeup")

;; TC-CONN-052 所有者线程阻塞 poll-set-wait!，另一线程 signal 后返回
(let ((w (make-wakeup))
      (result '()))
  (let ((owner (make-virtual-thread
                 (lambda ()
                   (wakeup-set-owner! w)
                   (set! result (wakeup-wait! w 1000))))))
    (virtual-thread-start! owner)
    (let loop ((i 0)) (when (< i 10000) (loop (+ i 1))))
    (wakeup-signal! w)
    (virtual-thread-join! owner))
  (test-equal "TC-CONN-052 waker signaled" #t (wakeup-signaled? w))
  (wakeup-close! w))

;; TC-CONN-054 非所有者调用 wakeup-wait! 抛 single-owner
(let ((w (make-wakeup))
      (check-result #f))
  (let ((owner-thread (make-virtual-thread (lambda () (wakeup-set-owner! w)))))
    (virtual-thread-start! owner-thread)
    (virtual-thread-join! owner-thread))
  (let ((other (make-virtual-thread
                 (lambda ()
                   (guard (e (else
                              (set! check-result
                                    (and (error-object? e)
                                         (if (string-contains (error-object-message e)
                                                              "single-owner") #t #f)))))
                     (wakeup-wait! w 0)
                     (set! check-result #f))))))
    (virtual-thread-start! other)
    (virtual-thread-join! other))
  (test-equal "TC-CONN-054 single-owner enforced" #t check-result)
  (wakeup-close! w))

;; TC-CONN-054 close 后 signal 不抛
(let ((w (make-wakeup)))
  (wakeup-close! w)
  (test-equal "TC-CONN-054 signal after close no error" #t
              (guard (e (else #f)) (wakeup-signal! w) #t)))

(test-end "connection-wakeup")
