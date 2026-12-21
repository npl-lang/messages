(define-library (connection wakeup)
  ;; 出站唤醒原语（T-CONN-014 / ADR-0003）：所有者线程用一次 poll-set-wait!
  ;; 同时等待 socket 可读 ∨ 出站队列非空；其它线程只允许 wakeup-signal!。
  ;; 单所有者：仅所有者线程可 transport-read!/reset-parser!/写 socket；
  ;; 其它线程调用这些会抛 "single-owner" 错误。
  (export make-wakeup wakeup-attach! wakeup-signal! wakeup-close!
          wakeup-wait! wakeup-signaled? wakeup-set-owner!)
  (import (scheme base)
          (npl net)
          (npl thread virtual))
  (begin
    (define-record-type <wakeup>
      (%make-wakeup ps waker owner closed?) wakeup?
      (ps wakeup-ps)
      (waker wakeup-waker)
      (owner wakeup-owner wakeup-owner-set!)
      (closed? wakeup-closed? wakeup-closed-set!))

    (define (make-wakeup)
      (let ((ps (make-poll-set))
            (w (make-waker)))
        (poll-set-add-waker! ps w)
        (%make-wakeup ps w #f #f)))

    (define (wakeup-attach! wakeup socket)
      ;; 把 socket 的可读事件加入 poll-set（ADR-0003：socket 可读 ∨ 出站非空）。
      (poll-set-add! (wakeup-ps wakeup) socket)
      wakeup)

    (define (wakeup-signal! wakeup)
      ;; 任何线程可调用（内部 waker-set!），不触碰 socket/解析器。
      (unless (wakeup-closed? wakeup)
        (waker-set! (wakeup-waker wakeup))))

    (define (wakeup-close! wakeup)
      (wakeup-closed-set! wakeup #t)
      (waker-close! (wakeup-waker wakeup))
      (poll-set-close! (wakeup-ps wakeup)))

    (define (wakeup-wait! wakeup timeout)
      ;; 仅所有者线程调用；poll-set-wait! 一次等待可读或唤醒。
      (assert-owner wakeup)
      (poll-set-wait! (wakeup-ps wakeup) timeout))

    (define (wakeup-signaled? wakeup)
      (waker-signaled? (wakeup-waker wakeup)))

    (define (wakeup-set-owner! wakeup)
      (wakeup-owner-set! wakeup (current-virtual-thread)))

    (define (assert-owner wakeup)
      (let ((owner (wakeup-owner wakeup)))
        (when (and owner (not (eq? owner (current-virtual-thread))))
          (error "single-owner: current thread is not the owner"))))
    ))
