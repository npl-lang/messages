(define-library (testkit clock)
  ;; 可控时钟：测试中用 fake-clock 替代真实时间。
  (export real-now-ms clock-now make-fake-clock fake-clock?
          fake-clock-now fake-clock-set! fake-clock-advance!)
  (import (scheme base)
          (scheme case-lambda)
          (npl time))
  (begin
    (define (real-now-ms)
      (let ((t (current-time time-utc)))
        (+ (* (time-second t) 1000)
           (quotient (time-nanosecond t) 1000000))))

    (define-record-type <fake-clock>
      (%make-fake-clock t)
      fake-clock?
      (t %fake-clock-t %fake-clock-t-set!))

    (define make-fake-clock
      (case-lambda
        (() (%make-fake-clock 0))
        ((t) (%make-fake-clock t))))

    (define (clock-now c)
      (if (fake-clock? c) (%fake-clock-t c) (real-now-ms)))

    (define (fake-clock-now c) (%fake-clock-t c))

    (define (fake-clock-set! c t)
      (%fake-clock-t-set! c t)
      c)

    (define (fake-clock-advance! c delta)
      (%fake-clock-t-set! c (+ (%fake-clock-t c) delta))
      c)))
