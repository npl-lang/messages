(define-library (web middleware)
  ;; 中间件：包装 (request -> response) 处理器。
  (export wrap-middleware body-limit rate-limit security-headers)
  (import (scheme base)
          (npl http))
  (begin
    (define (wrap-middleware handler middlewares)
      (let loop ((ms (reverse middlewares)) (h handler))
        (if (null? ms) h (loop (cdr ms) ((car ms) h)))))

    (define (body-limit max)
      (lambda (handler)
        (lambda (req)
          (let ((body (http-request-body req)))
            (if (and body (> (bytevector-length body) max))
                (make-http-response 413 "Payload Too Large"
                                    '(("Content-Type" . "text/plain"))
                                    "Payload Too Large")
                (handler req))))))

    (define (rate-limit max per-key)
      (let ((counts '()))
        (lambda (handler)
          (lambda (req)
            (let* ((key (per-key req))
                   (p (assoc key counts))
                   (n (if p (cdr p) 0)))
              (if (>= n max)
                  (make-http-response 429 "Too Many Requests"
                                      '(("Content-Type" . "text/plain"))
                                      "Too Many Requests")
                  (begin
                    (set! counts
                          (if p
                              (map (lambda (e)
                                     (if (equal? (car e) key)
                                         (cons key (+ n 1)) e))
                                   counts)
                              (cons (cons key 1) counts)))
                    (handler req))))))))

    (define (security-headers . maybe-extra)
      (let ((extra (if (null? maybe-extra) '() (car maybe-extra))))
        (lambda (handler)
          (lambda (req)
            (let* ((resp (handler req))
                   (hdrs (http-response-headers resp))
                   (h1 (http-header-set hdrs
                                        "X-Content-Type-Options" "nosniff"))
                   (h2 (http-header-set h1
                                        "X-Frame-Options" "DENY"))
                   (h3 (http-header-set h2
                                        "Content-Security-Policy"
                                        "default-src 'self'")))
              (make-http-response (http-response-status resp)
                                  (http-response-reason resp)
                                  (append extra h3)
                                  (http-response-body resp)))))))))
