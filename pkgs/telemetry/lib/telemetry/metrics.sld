(define-library (telemetry metrics)
  ;; 轻量指标注册表，输出 Prometheus 文本格式。
  (export metrics? make-metrics metric-register! metric-inc! metric-set!
          metric-get metrics->alist metrics->prometheus)
  (import (scheme base) (scheme cxr) (scheme write))
  (begin
    (define-record-type <metrics>
      (%make-metrics entries)
      metrics?
      (entries %metrics-entries %metrics-entries-set!))

    (define (make-metrics) (%make-metrics '()))

    (define (find-entry reg name)
      (let loop ((xs (%metrics-entries reg)))
        (cond ((null? xs) #f)
              ((eq? (car (car xs)) name) (car xs))
              (else (loop (cdr xs))))))

    (define (replace-entry reg name entry)
      (%metrics-entries-set!
        reg
        (map (lambda (e) (if (eq? (car e) name) entry e))
             (%metrics-entries reg))))

    (define (valid-metric-name? name)
      (and (symbol? name)
           (let ((s (symbol->string name)))
             (and (> (string-length s) 0)
                  (let loop ((i 0))
                    (cond ((= i (string-length s)) #t)
                          ((or (char=? (string-ref s i) #\newline)
                               (char=? (string-ref s i) #\")
                               (char=? (string-ref s i) #\space))
                           #f)
                          (else (loop (+ i 1)))))))))

    (define (metric-register! reg name type help)
      (unless (valid-metric-name? name)
        (error "invalid metric name" name))
      (when (find-entry reg name)
        (error "metric already registered" name))
      (unless (or (eq? type 'counter) (eq? type 'gauge))
        (error "metric-register!: type must be 'counter or 'gauge" type))
      (begin
            (%metrics-entries-set!
              reg
              (cons (list name type help 0) (%metrics-entries reg)))
            reg))

    (define (metric-inc! reg name . maybe-amount)
      (let* ((amount (if (null? maybe-amount) 1 (car maybe-amount)))
             (e (or (find-entry reg name)
                    (begin (metric-register! reg name 'counter "")
                           (find-entry reg name)))))
        (replace-entry reg name (list name (cadr e) (caddr e)
                                      (+ (cadddr e) amount)))
        reg))

    (define (metric-set! reg name value)
      (let ((e (or (find-entry reg name)
                   (begin (metric-register! reg name 'gauge "")
                          (find-entry reg name)))))
        (replace-entry reg name (list name (cadr e) (caddr e) value))
        reg))

    (define (metric-get reg name . maybe-default)
      (let ((e (find-entry reg name)))
        (if e
            (cadddr e)
            (if (null? maybe-default) #f (car maybe-default)))))

    (define (metrics->alist reg)
      (map (lambda (e) (cons (car e) (cadddr e))) (%metrics-entries reg)))

    (define (metrics->prometheus reg)
      (let ((out (open-output-string)))
        (for-each
          (lambda (e)
            (display "# HELP " out)
            (display (car e) out)
            (display " " out)
            (display (caddr e) out)
            (newline out)
            (display "# TYPE " out)
            (display (car e) out)
            (display " " out)
            (display (if (eq? (cadr e) 'counter) "counter" "gauge") out)
            (newline out)
            (display (car e) out)
            (display " " out)
            (write (cadddr e) out)
            (newline out))
          (%metrics-entries reg))
        (get-output-string out)))))
