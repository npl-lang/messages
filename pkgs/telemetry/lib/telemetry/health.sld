(define-library (telemetry health)
  ;; 健康检查状态：供 /healthz /readyz 汇总。
  (export health? make-health health-set! health-get health-ok?
          health->alist health-failures)
  (import (scheme base) (scheme cxr))
  (begin
    (define-record-type <health>
      (%make-health checks)
      health?
      (checks %health-checks %health-checks-set!))

    (define (make-health) (%make-health '()))

    (define (health-set! h name ok? detail)
      (%health-checks-set!
        h
        (let loop ((xs (%health-checks h)) (acc '()) (done? #f))
          (cond ((null? xs)
                 (reverse (if done? acc (cons (list name ok? detail) acc))))
                ((eq? (car (car xs)) name)
                 (loop (cdr xs) (cons (list name ok? detail) acc) #t))
                (else
                 (loop (cdr xs) (cons (car xs) acc) done?)))))
      h)

    (define (health-get h name)
      (let loop ((xs (%health-checks h)))
        (cond ((null? xs) #f)
              ((eq? (car (car xs)) name) (car xs))
              (else (loop (cdr xs))))))

    (define (health-ok? h)
      (let loop ((xs (%health-checks h)))
        (cond ((null? xs) #t)
              ((cadr (car xs)) (loop (cdr xs)))
              (else #f))))

    (define (health->alist h)
      (map (lambda (c) (cons (car c) (list (cadr c) (caddr c))))
           (%health-checks h)))

    (define (health-failures h)
      (let loop ((xs (%health-checks h)) (acc '()))
        (cond ((null? xs) (reverse acc))
              ((cadr (car xs)) (loop (cdr xs) acc))
              (else (loop (cdr xs) (cons (car (car xs)) acc))))))))
