(define-library (xmpp stanza)
  ;; stanza 构造与校验（T-XMPP-004）：make-message/iq/presence 生成 SXML，
  ;; 访问器取 type/id/from/to/lang，validate-stanza 校验顶层元素与 IQ type。
  (export make-message make-iq make-presence
          stanza-type stanza-id stanza-from stanza-to stanza-lang validate-stanza)
  (import (scheme base)
          (scheme cxr)
          (npl sxml))
  (begin
    ;; attrs 为位置列表 (from to type id [lang])，#f 表示该属性缺省。
    (define (pos->alist attrs)
      (let ((from (list-ref attrs 0 #f))
            (to (list-ref attrs 1 #f))
            (type (list-ref attrs 2 #f))
            (id (list-ref attrs 3 #f))
            (lang (list-ref attrs 4 #f)))
        (filter
          (lambda (p) p)
          (list (and from (list 'from from))
                (and to (list 'to to))
                (and type (list 'type type))
                (and id (list 'id id))
                (and lang (list 'xml:lang lang))))))

    (define (list-ref xs i . d)
      (if (< i (length xs)) (list-ref-impl xs i)
          (if (null? d) #f (car d))))
    (define (list-ref-impl xs i) (if (= i 0) (car xs) (list-ref-impl (cdr xs) (- i 1))))

    (define (filter pred xs)
      (let loop ((ys xs) (acc '()))
        (cond ((null? ys) (reverse acc))
              ((pred (car ys)) (loop (cdr ys) (cons (car ys) acc)))
              (else (loop (cdr ys) acc)))))

    (define (make-stanza tag attrs children)
      (let ((a (pos->alist attrs)))
        (if (null? a) (cons tag children) (cons tag (cons (cons '@ a) children)))))

    (define (make-message attrs . children)
      (make-stanza 'message attrs children))
    (define (make-iq attrs . children)
      (make-stanza 'iq attrs children))
    (define (make-presence attrs . children)
      (make-stanza 'presence attrs children))

    (define (sattr s name)
      (let ((v (sxml-attr s name)))
        (and v v)))

    (define (stanza-type s) (sattr s 'type))
    (define (stanza-id s) (sattr s 'id))
    (define (stanza-from s) (sattr s 'from))
    (define (stanza-to s) (sattr s 'to))
    (define (stanza-lang s) (sattr s 'xml:lang))

    (define (type-member? x xs)
      (if (member x xs) #t #f))

    (define (validate-stanza s)
      (guard (_ (else #f))
        (unless (and (pair? s) (symbol? (car s))) #f)
        (let ((tag (car s)))
          (cond
            ((eq? tag 'message)
             (or (not (stanza-type s))
                 (type-member? (stanza-type s)
                               '("chat" "groupchat" "headline" "error" "normal"))))
            ((eq? tag 'iq)
             (type-member? (stanza-type s) '("get" "set" "result" "error")))
            ((eq? tag 'presence)
             (or (not (stanza-type s))
                 (type-member? (stanza-type s)
                               '("available" "unavailable" "subscribe" "subscribed"
                                 "unsubscribe" "unsubscribed" "probe" "error"))))
            (else #f)))))))
