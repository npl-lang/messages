(define-library (telemetry log)
  ;; 结构化日志：JSON 行，带时间戳与关联 ID。
  (export make-logger log! logger-level)
  (import (scheme base)
          (scheme write)
          (npl time)
          (npl json))
  (begin
    (define (now-ms)
      (let ((t (current-time time-utc)))
        (+ (* (time-second t) 1000)
           (quotient (time-nanosecond t) 1000000))))

    (define (rank sev)
      (case sev
        ((debug) 0) ((info) 1) ((warn) 2) ((error) 3)
        (else 1)))

    (define-record-type <logger>
      (%make-logger level port)
      logger?
      (level logger-level)
      (port %logger-port))

    (define (make-logger level . maybe-port)
      (%make-logger level
                    (if (null? maybe-port) (current-output-port) (car maybe-port))))

    (define (log! logger sev message . fields)
      (when (>= (rank sev) (rank (logger-level logger)))
        (let* ((fields-alist
                 (let loop ((xs fields) (acc '()))
                   (cond ((null? xs) (reverse acc))
                         ((null? (cdr xs))
                          (loop '() (cons (cons 'message (car xs)) acc)))
                         (else
                          (loop (cddr xs)
                                (cons (cons (car xs) (cadr xs)) acc))))))
               (payload
                 (append (list (cons 'ts (now-ms))
                               (cons 'severity (symbol->string sev))
                               (cons 'message message))
                         fields-alist)))
          (write-string (json->string payload) (%logger-port logger))
          (newline (%logger-port logger)))))))
