(define-library (web router)
  ;; 轻量路由：方法 + 路径模板（{name} 捕获）匹配。
  (export router? make-router router-add! router-match router-routes)
  (import (scheme base) (scheme cxr))
  (begin
    (define-record-type <router>
      (%make-router routes)
      router?
      (routes router-routes %router-routes-set!))

    (define (make-router) (%make-router '()))

    (define (split-path s)
      (let ((n (string-length s)))
        (let loop ((i 0) (start 0) (acc '()))
          (cond ((= i n)
                 (reverse (cons (substring s start i) acc)))
                ((char=? (string-ref s i) #\/)
                 (loop (+ i 1) (+ i 1)
                       (cons (substring s start i) acc)))
                (else (loop (+ i 1) start acc))))))

    (define (capture-name? seg)
      (and (>= (string-length seg) 2)
           (char=? (string-ref seg 0) #\{)
           (char=? (string-ref seg (- (string-length seg) 1)) #\})))

    (define (router-add! r method pattern handler)
      (%router-routes-set!
        r
        (cons (list method (split-path pattern) handler)
              (router-routes r)))
      r)

    (define (match-segments pat actual)
      (let loop ((ps pat) (as actual) (params '()))
        (cond ((and (null? ps) (null? as)) (reverse params))
              ((null? ps) #f)
              ((null? as) #f)
              ((capture-name? (car ps))
               (loop (cdr ps) (cdr as)
                     (cons (cons (substring (car ps) 1
                                            (- (string-length (car ps)) 1))
                                 (car as))
                           params)))
              ((string=? (car ps) (car as)) (loop (cdr ps) (cdr as) params))
              (else #f))))

    ;; 返回 (values handler params)；未匹配返回 (values #f '())。
    (define (router-match r method path)
      (let loop ((routes (router-routes r)))
        (cond ((null? routes) (values #f '()))
              ((and (string=? (car (car routes)) method)
                    (match-segments (cadr (car routes)) (split-path path)))
               => (lambda (params) (values (caddr (car routes)) params)))
              (else (loop (cdr routes))))))))
