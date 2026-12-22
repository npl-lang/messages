(define-library (xmpp xep-iq)
  ;; T-XEP-001/002/004/005/006：常见 IQ 特性（ping / disco / last / time / version）。
  ;; 纯 SXML 层，无副作用；c2s 在 bound 阶段调用 iq-response 并发送响应。
  (export iq-response disco-features)
  (import (scheme base)
          (scheme cxr)
          (npl string)
          (npl time)
          (xmpp errors))
  (begin
    (define disco-features
      '("urn:xmpp:ping" "http://jabber.org/protocol/disco#info"
        "http://jabber.org/protocol/disco#items" "jabber:iq:last"
        "urn:xmpp:time" "jabber:iq:version" "urn:xmpp:mam:2"))

    (define (attr-of s name)
      (if (and (pair? s) (pair? (cdr s)) (pair? (cadr s)) (eq? (caadr s) '@))
          (let loop ((xs (cdadr s)))
            (cond ((null? xs) #f)
                  ((eq? (caar xs) name)
                   (let ((d (cdar xs))) (if (pair? d) (car d) d)))
                  (else (loop (cdr xs)))))
          #f))

    (define (child-of stanza name)
      (let loop ((xs (cdr stanza)))
        (cond ((null? xs) #f)
              ((and (pair? (car xs)) (eq? (caar xs) name)) (car xs))
              (else (loop (cdr xs))))))

    (define (first-child-name stanza)
      (let loop ((xs (cdr stanza)))
        (cond ((null? xs) #f)
              ((and (pair? (car xs)) (symbol? (caar xs)) (eq? (caar xs) '@))
               (loop (cdr xs)))
              ((and (pair? (car xs)) (symbol? (caar xs))) (caar xs))
              (else (loop (cdr xs))))))

    (define (pad n width)
      (let ((s (number->string n)))
        (string-append (make-string (- width (string-length s)) #\0) s)))

    (define (utc-now-string)
      (let ((d (current-date)))
        (string-append (pad (date-year d) 4) "-"
                       (pad (date-month d) 2) "-"
                       (pad (date-day d) 2) "T"
                       (pad (date-hour d) 2) ":"
                       (pad (date-minute d) 2) ":"
                       (pad (date-second d) 2) "Z")))

    (define (result id . children)
      (cons 'iq (cons (list '@ (list 'type "result") (list 'id id)) children)))

    (define (feature-list)
      (map (lambda (f) (list 'feature (list '@ (list 'var f)))) disco-features))

    ;; iq-response : stanza -> (SXML ...) | #f
    (define (iq-response stanza)
      (let ((id (or (attr-of stanza 'id) ""))
            (type (attr-of stanza 'type))
            (name (first-child-name stanza)))
        (cond
          ((not (equal? type "get")) #f)
          ((eq? name 'ping)
           (list (result id)))
          ((eq? name 'query)
           (let ((ns (attr-of (child-of stanza 'query) 'xmlns)))
             (cond
               ((equal? ns "http://jabber.org/protocol/disco#info")
                (list (result id
                        (cons 'query
                          (cons (list '@ (list 'xmlns ns))
                                (cons (list 'identity
                                        (list '@ (list 'category "server") (list 'type "im")))
                                      (feature-list)))))))
               ((equal? ns "http://jabber.org/protocol/disco#items")
                (list (result id (list 'query (list '@ (list 'xmlns ns))))))
               ((equal? ns "jabber:iq:version")
                (list (result id
                        (list 'query (list '@ (list 'xmlns ns))
                              (list 'name "npl-messages")
                              (list 'version "0.1.0")))))
               ((equal? ns "jabber:iq:last")
                (list (result id
                        (list 'query (list '@ (list 'xmlns ns) (list 'seconds "0"))))))
               (else (list (stanza-error stanza 'feature-not-implemented 'cancel))))))
          ((eq? name 'time)
           (list (result id
                   (list 'time (list '@ (list 'xmlns "urn:xmpp:time"))
                         (list 'tzo "+00:00")
                         (list 'utc (utc-now-string))))))
          (else (list (stanza-error stanza 'feature-not-implemented 'cancel))))))))
