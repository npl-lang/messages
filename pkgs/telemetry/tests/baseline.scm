(import (scheme base)
        (npl test)
        (npl string)
        (telemetry metrics)
        (telemetry health))

(define (count-substr needle hay)
  (let ((n (string-length needle)))
    (let loop ((i 0) (acc 0))
      (if (> i (- (string-length hay) n))
          acc
          (loop (+ i 1) (if (string=? (substring hay i (+ i n)) needle) (+ acc 1) acc))))))

(test-begin "telemetry-baseline")

;; TC-TELE-012 重复注册报错
(let ((m (make-metrics)))
  (metric-register! m 'connections 'gauge "connections")
  (metric-set! m 'connections 12)
  (let ((cond (test-caught (lambda () (metric-register! m 'connections 'gauge "dup")))))
    (test-assert "TC-TELE-012 duplicate register error" (error-object? cond))
    (test-equal "TC-TELE-012 value preserved" 12 (metric-get m 'connections))))

;; TC-TELE-013 未注册名自增 / gauge 不被 inc 影响
(let ((m (make-metrics)))
  (metric-register! m 'connections 'gauge "connections")
  (metric-set! m 'connections 12)
  (metric-inc! m 'stanzas)
  (metric-inc! m 'stanzas 4)
  (test-equal "TC-TELE-013 counter" 5 (metric-get m 'stanzas))
  (test-equal "TC-TELE-013 gauge untouched" 12 (metric-get m 'connections)))

;; TC-TELE-014 Prometheus HELP/TYPE 行
(let ((m (make-metrics)))
  (metric-register! m 'stanzas 'counter "stanzas total")
  (metric-register! m 'connections 'gauge "open connections")
  (let ((text (metrics->prometheus m)))
    (test-equal "TC-TELE-014 HELP" 2 (count-substr "# HELP" text))
    (test-equal "TC-TELE-014 TYPE" 2 (count-substr "# TYPE" text))
    (test-assert "TC-TELE-014 counter TYPE"
                 (string-contains text "# TYPE stanzas counter"))
    (test-assert "TC-TELE-014 gauge TYPE"
                 (string-contains text "# TYPE connections gauge"))))

;; TC-TELE-015 metric-set! 覆盖
(let ((m (make-metrics)))
  (metric-register! m 'connections 'gauge "connections")
  (metric-set! m 'connections 12)
  (metric-set! m 'connections 7)
  (test-equal "TC-TELE-015 overwrite" 7 (metric-get m 'connections))
  (test-equal "TC-TELE-015 alist" '((connections . 7)) (metrics->alist m)))

;; TC-TELE-016 非法指标名
(let ((m (make-metrics))
      (bad "bad\nname"))
  (let ((r (test-caught (lambda () (metric-register! m (string->symbol bad) 'gauge "bad")))))
    (test-assert "TC-TELE-016 invalid name rejected" (or r (not (metric-get m (string->symbol bad)))))))

;; TC-TELE-019/020 健康表空/恢复
(let ((h (make-health)))
  (test-equal "TC-TELE-019 missing" #f (health-get h 'nope))
  (test-equal "TC-TELE-019 failures empty" '() (health-failures h))
  (test-equal "TC-TELE-019 ok" #t (health-ok? h))
  (health-set! h 'db #t "ok")
  (health-set! h 'tls #f "expired")
  (health-set! h 'tls #t "renewed")
  (test-equal "TC-TELE-020 failures empty" '() (health-failures h))
  (test-equal "TC-TELE-020 ok" #t (health-ok? h))
  (test-equal "TC-TELE-020 detail" '(#t "renewed") (cdr (health-get h 'tls))))

(test-end "telemetry-baseline")
