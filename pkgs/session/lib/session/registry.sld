(define-library (session registry)
  ;; 会话注册表（T-SESS-001）：full JID -> 会话（含出站队列）。
  ;; 线程安全由 NPL 的 mutex 保护；I1 单所有者虚拟线程模型下仍保证并发注册无丢失。
  (export make-registry register-session unregister-session
          sessions-for-bare route-to-resource)
  (import (scheme base)
          (npl thread)
          (session outbound))
  (begin
    (define-record-type <registry>
      (%make-registry sessions mutex) registry?
      (sessions registry-sessions registry-sessions-set!)
      (mutex registry-mutex))

    (define (make-registry)
      (%make-registry '() (make-mutex)))

    (define (bare-jid full)
      (let ((slash (string-index-from full #\/ 0)))
        (if slash (substring full 0 slash) full)))

    (define (string-index-from s ch start)
      (let ((n (string-length s)))
        (let loop ((i start))
          (cond ((>= i n) #f)
                ((char=? (string-ref s i) ch) i)
                (else (loop (+ i 1)))))))

    (define (register-session reg full-jid . maybe-queue)
      (let ((q (if (null? maybe-queue) (make-outbound) (car maybe-queue))))
        (mutex-lock! (registry-mutex reg))
        (dynamic-wind
          (lambda () #f)
          (lambda ()
            (registry-sessions-set! reg
              (cons (cons full-jid q)
                    (filter (lambda (p) (not (string=? (car p) full-jid)))
                            (registry-sessions reg)))))
          (lambda () (mutex-unlock! (registry-mutex reg))))
        q))

    (define (filter pred xs)
      (let loop ((ys xs) (acc '()))
        (cond ((null? ys) (reverse acc))
              ((pred (car ys)) (loop (cdr ys) (cons (car ys) acc)))
              (else (loop (cdr ys) acc)))))

    (define (unregister-session reg full-jid)
      (mutex-lock! (registry-mutex reg))
      (dynamic-wind
        (lambda () #f)
        (lambda ()
          (registry-sessions-set! reg
            (filter (lambda (p) (not (string=? (car p) full-jid)))
                    (registry-sessions reg))))
        (lambda () (mutex-unlock! (registry-mutex reg)))))

    (define (sessions-for-bare reg bare)
      (let ((ss (registry-sessions reg)))
        (map car (filter (lambda (p) (string=? (bare-jid (car p)) bare)) ss))))

    (define (route-to-resource reg full-jid)
      (let ((p (assoc full-jid (registry-sessions reg))))
        (and p (cdr p))))))
