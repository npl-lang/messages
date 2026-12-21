(define-library (xmpp serializer)
  ;; XMPP stanza 序列化（T-XMPP-002）：SXML -> bytevector，确定性属性顺序，
  ;; 转义 &<>"'，无 BOM；stream-header/stream-close 生成流头尾。
  (export serialize-stanza stream-header stream-close)
  (import (scheme base)
          (scheme write)
          (npl binary)
          (npl uuid))
  (begin
    (define (escape s attr?)
      (if (not (string? s)) (set! s "") #f)
      (let ((out (open-output-string)))
        (let loop ((i 0))
          (if (= i (string-length s))
              (get-output-string out)
              (let ((c (string-ref s i)))
                (case c
                  ((#\&) (display "&amp;" out))
                  ((#\<) (display "&lt;" out))
                  ((#\>) (display "&gt;" out))
                  ((#\") (display "&quot;" out))
                  ((#\') (display "&apos;" out))
                  (else (write-char c out)))
                (loop (+ i 1)))))))

    ;; 属性顺序：from,to,type,id,xml:lang，其余按原顺序追加。
    (define attr-order '(from to type id xml:lang))
    (define (attr-rank name)
      (let loop ((xs attr-order) (i 0))
        (cond ((null? xs) (+ i 100))
              ((eq? name (car xs)) i)
              (else (loop (cdr xs) (+ i 1))))))
    (define (attr< a b)
      (< (attr-rank (car a)) (attr-rank (car b))))

    (define (sort-attrs attrs)
      ;; 简单插入排序（稳定），保持确定性。
      (let loop ((ys attrs) (acc '()))
        (if (null? ys) acc
            (loop (cdr ys) (insert (car ys) acc)))))
    (define (insert x xs)
      (cond ((null? xs) (list x))
            ((attr< x (car xs)) (cons x xs))
            (else (cons (car xs) (insert x (cdr xs))))))

    (define (name->string n)
      (if (symbol? n) (symbol->string n) n))

    (define (write-node node out)
      (cond
        ((string? node) (display (escape node #f) out))
        ((pair? node)
         (let* ((tag (name->string (car node)))
                (rest (cdr node))
                (attrs (if (and (pair? rest) (pair? (car rest))
                                (eq? (caar rest) '@))
                           (cdar rest)
                           '()))
                (children (if (and (pair? rest) (pair? (car rest))
                                   (eq? (caar rest) '@))
                              (cdr rest)
                              rest)))
           (display "<" out)
           (display tag out)
           (for-each
             (lambda (a)
               (display " " out)
               (display (name->string (car a)) out)
               (display "='" out)
               (let ((d (cdr a)))
                 (let ((val (if (pair? d) (car d) d)))
                   (display (escape val #t) out)))
               (display "'" out))
             (sort-attrs attrs))
           (if (null? children)
               (display "/>" out)
               (begin
                 (display ">" out)
                 (for-each (lambda (c) (write-node c out)) children)
                 (display "</" out)
                 (display tag out)
                 (display ">" out)))))))

    ;; serialize-stanza : SXML -> bytevector（UTF-8，无 BOM）
    (define (serialize-stanza sxml)
      (let ((out (open-output-string)))
        (write-node sxml out)
        (string->utf8 (get-output-string out))))

    ;; stream-header : domain -> bytevector
    (define (stream-header domain)
      (let ((out (open-output-string))
            (id (uuid->string (uuid-v7))))
        (display "<?xml version='1.0'?>" out)
        (display "<stream:stream to='" out)
        (display domain out)
        (display "' id='" out)
        (display id out)
        (display "' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>" out)
        (string->utf8 (get-output-string out))))

    ;; stream-close : bytevector
    (define (stream-close)
      (string->utf8 "</stream:stream>"))))
