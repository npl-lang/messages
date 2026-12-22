(define-library (messages context)
  ;; service-ctx：显式传给各服务模块的组装上下文。
  (export context? make-context context-config context-hooks context-domain
          context-now context-log context-storage context-set-storage!
          context-jobs context-set-jobs! context-registry context-set-registry!
          make-default-logger)
  (import (scheme base)
          (scheme write)
          (npl time)
          (messages config))
  (begin
    (define (now-ms)
      (let ((t (current-time time-utc)))
        (+ (* (time-second t) 1000)
           (quotient (time-nanosecond t) 1000000))))

    (define (severity-rank sev)
      (case sev
        ((debug) 0) ((info) 1) ((warn) 2) ((error) 3)
        (else 1)))

    (define (make-default-logger level)
      (let ((threshold (severity-rank level)))
        (lambda (sev msg . fields)
          (when (>= (severity-rank sev) threshold)
            (display (number->string (now-ms)))
            (display " ")
            (display (symbol->string sev))
            (display " ")
            (display msg)
            (for-each (lambda (f) (display " ") (write f)) fields)
            (newline)))))

    (define-record-type <context>
      (%make-context config hooks now-fn log-fn storage jobs registry)
      context?
      (config context-config)
      (hooks context-hooks)
      (now-fn %context-now)
      (log-fn %context-log)
      (storage %context-storage %context-storage-set!)
      (jobs %context-jobs %context-jobs-set!)
      (registry %context-registry %context-registry-set!))

    (define (make-context config hooks)
      (%make-context config hooks now-ms
                     (make-default-logger (config-ref config 'log-level "info"))
                     #f #f #f))

    (define (context-domain ctx)
      (config-ref (context-config ctx) 'domain))

    (define (context-now ctx) ((%context-now ctx)))

    (define (context-log ctx sev msg . fields)
      (apply (%context-log ctx) sev msg fields))

    (define (context-storage ctx) (%context-storage ctx))
    (define (context-set-storage! ctx s) (%context-storage-set! ctx s) ctx)
    (define (context-jobs ctx) (%context-jobs ctx))
    (define (context-set-jobs! ctx j) (%context-jobs-set! ctx j) ctx)
    (define (context-registry ctx) (%context-registry ctx))
    (define (context-set-registry! ctx r) (%context-registry-set! ctx r) ctx)))
