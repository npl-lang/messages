(define-library (session outbound)
  ;; 有界出站队列（T-SESS-002 / ADR-0003）：单所有者线程写出，其它线程只入队。
  ;; 背压策略：满时返回 #f（reject）或丢弃最旧（drop-oldest）。
  (export make-outbound enqueue-outbound dequeue-outbound queue-full? queue-size)
  (import (scheme base))
  (begin
    (define-record-type <outbound>
      (%make-outbound items capacity policy) outbound?
      (items outbound-items outbound-items-set!)
      (capacity outbound-capacity)
      (policy outbound-policy))

    (define (make-outbound . maybe-opts)
      (let ((opts (if (null? maybe-opts) '() (car maybe-opts))))
        (let ((cap (let ((p (assq 'capacity opts))) (if p (cdr p) 16)))
              (policy (let ((p (assq 'policy opts))) (if p (cdr p) 'reject))))
          (%make-outbound '() cap policy))))

    (define (queue-full? q)
      (>= (length (outbound-items q)) (outbound-capacity q)))

    (define (queue-size q) (length (outbound-items q)))

    (define (enqueue-outbound q item)
      (if (not (queue-full? q))
          (begin (outbound-items-set! q
                                      (append (outbound-items q) (list item)))
                 #t)
          (if (eq? (outbound-policy q) 'drop-oldest)
              (begin
                (outbound-items-set! q
                                     (append (cdr (outbound-items q)) (list item)))
                #t)
              #f)))

    (define (dequeue-outbound q)
      (let ((items (outbound-items q)))
        (if (null? items)
            #f
            (begin (outbound-items-set! q (cdr items)) (car items)))))))
