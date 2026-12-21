(define-library (messaging router)
  ;; 本地在线路由（T-MSG-001，I1 子集）：bare/full JID 在线投递、
  ;; from 强制改为发送者 full JID、to 重写、离线返回 recipient-unavailable。
  (export route-message)
  (import (scheme base)
          (scheme cxr)
          (npl string)
          (session registry)
          (session outbound)
          (xmpp errors))
  (begin
    (define (attr-of s name)
      (if (and (pair? s) (pair? (cdr s)) (pair? (cadr s)) (eq? (caadr s) '@))
          (let loop ((xs (cdadr s)))
            (cond ((null? xs) #f)
                  ((eq? (caar xs) name)
                   (let ((d (cdar xs))) (if (pair? d) (car d) d)))
                  (else (loop (cdr xs)))))
          #f))

    (define (set-attr s name value)
      ;; 替换/追加 SXML 属性（保持原有属性结构）
      (let ((attrs (if (and (pair? (cdr s)) (pair? (cadr s)) (eq? (caadr s) '@))
                       (cdadr s) '())))
        (let ((new-attrs (upsert attrs name value))
              (children (if (and (pair? (cdr s)) (pair? (cadr s)) (eq? (caadr s) '@))
                            (cddr s) (cdr s))))
          (cons (car s) (cons (cons '@ new-attrs) children)))))

    (define (upsert attrs name value)
      (let loop ((xs attrs) (acc '()) (found? #f))
        (cond ((null? xs)
               (reverse (if found? acc (cons (list name value) acc))))
              ((eq? (caar xs) name)
               (loop (cdr xs) (cons (list name value) acc) #t))
              (else (loop (cdr xs) (cons (car xs) acc) found?)))))

    ;; route-message : registry sender-full-jid stanza -> response-error | #t
    (define (route-message reg sender-full stanza)
      (let ((to (attr-of stanza 'to)))
        (cond
          ((not to) (error-stanza stanza 'bad-request 'modify))
          (else
           (let* ((slash (string-index to #\/ 0))
                  (bare (if slash (substring to 0 slash) to))
                  (resource (if slash (substring to (+ slash 1) (string-length to)) #f))
                  (target-full (if resource
                                   to
                                   (let ((sessions (sessions-for-bare reg bare)))
                                     (if (null? sessions) #f (car sessions))))))
             (cond
               ((not target-full)
                (if resource
                    (error-stanza stanza 'item-not-found 'cancel)
                    (error-stanza stanza 'recipient-unavailable 'wait)))
               (else
                (let ((q (route-to-resource reg target-full)))
                  (if (not q)
                      (error-stanza stanza 'recipient-unavailable 'wait)
                      (begin
                        ;; from 强制改为发送者 full JID，to 重写为目标 full JID
                        (let ((rewritten (set-attr (set-attr stanza 'from sender-full)
                                                   'to target-full)))
                          (enqueue-outbound q rewritten))
                        #t))))))))))

    (define (string-index s ch start)
      (let ((n (string-length s)))
        (let loop ((i start))
          (cond ((>= i n) #f)
                ((char=? (string-ref s i) ch) i)
                (else (loop (+ i 1)))))))

    (define (error-stanza stanza cond type)
      (stanza-error stanza cond type))))
