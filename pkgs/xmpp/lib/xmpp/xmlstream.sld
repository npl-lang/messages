(define-library (xmpp xmlstream)
  ;; XMPP 增量 XML 流解析器（T-XMPP-001 / XD §1.1）。
  (export make-stream-parser make-limits default-limits stream-parser?
          feed! next-stanza reset-parser! stream-close
          stream-open stream-id stream-to stream-version stream-xmlns stream-closed? stream-open-count
          xmpp-stream-error? xmpp-stream-error-condition)
  (import (scheme base)
          (scheme char)
          (scheme cxr)
          (npl binary)
          (npl string)
          (npl uuid)
          (npl sxml))
  (begin
    (define-record-type <xmpp-stream-error>
      (%make-xmpp-stream-error condition detail)
      xmpp-stream-error?
      (condition xmpp-stream-error-condition)
      (detail xmpp-stream-error-detail))

    (define (stream-error cond . maybe-detail)
      (raise (%make-xmpp-stream-error cond
                                      (if (null? maybe-detail) #f (car maybe-detail)))))

    (define-record-type <limits>
      (%make-limits max-stanza-bytes max-depth max-attrs domain)
      limits?
      (max-stanza-bytes limit-max-stanza-bytes)
      (max-depth limit-max-depth)
      (max-attrs limit-max-attrs)
      (domain limit-domain))

    (define default-limits (%make-limits 65536 32 64 "localhost"))

    (define (make-limits . maybe-alist)
      (let ((al (if (null? maybe-alist) '() (car maybe-alist))))
        (define (pick key default)
          (let ((p (assq key al))) (if p (cdr p) default)))
        (%make-limits (pick 'max-stanza-bytes 65536)
                      (pick 'max-depth 32)
                      (pick 'max-attrs 64)
                      (pick 'domain "localhost"))))

    (define-record-type <stream-parser>
      (%make-parser limits buf queue sid to version xmlns closed? open-count) stream-parser?
      (limits parser-limits)
      (buf parser-buf parser-buf-set!)
      (queue parser-queue parser-queue-set!)
      (sid stream-id stream-id-set!)
      (to stream-to stream-to-set!)
      (version stream-version stream-version-set!)
      (xmlns stream-xmlns stream-xmlns-set!)
      (closed? stream-closed? stream-closed-set!)
      (open-count stream-open-count stream-open-count-set!))

    (define (make-stream-parser . maybe-limits)
      (let ((lim (if (null? maybe-limits) default-limits (car maybe-limits))))
        (%make-parser lim "" '() #f #f #f #f #f 0)))

    (define (starts-with? s prefix)
      (and (>= (string-length s) (string-length prefix))
           (string=? (substring s 0 (string-length prefix)) prefix)))

    (define (split-tokens s)
      (let ((len (string-length s)))
        (let loop ((i 0) (cur '()) (out '()) (q #f))
          (cond
            ((>= i len) (reverse (if (null? cur) out (cons (list->string (reverse cur)) out))))
            (else
             (let ((c (string-ref s i)))
               (cond
                 (q (loop (+ i 1) (cons c cur) out (if (char=? c q) #f q)))
                 ((or (char=? c #\') (char=? c #\"))
                  (loop (+ i 1) (cons c cur) out c))
                 ((char-whitespace? c)
                  (if (null? cur) (loop (+ i 1) '() out #f)
                      (loop (+ i 1) '() (cons (list->string (reverse cur)) out) #f)))
                 (else (loop (+ i 1) (cons c cur) out #f)))))))))

    (define (unquote-value s)
      (let ((len (string-length s)))
        (if (and (>= len 2)
                 (or (and (char=? (string-ref s 0) #\')
                          (char=? (string-ref s (- len 1)) #\'))
                     (and (char=? (string-ref s 0) #\")
                          (char=? (string-ref s (- len 1)) #\"))))
            (substring s 1 (- len 1))
            s)))

    ;; 返回 (values name attrs self-closing?)
    (define (parse-tag-inner inner)
      (let* ((trimmed (string-trim-right inner))
             (tlen (string-length trimmed))
             (self? (and (> tlen 0) (char=? (string-ref trimmed (- tlen 1)) #\/)))
             (body (if self? (substring trimmed 0 (- tlen 1)) trimmed))
             (toks (split-tokens body)))
        (if (null? toks)
            (stream-error 'bad-format)
            (let ((name (string->symbol (car toks)))
                  (attrs (map (lambda (tok)
                                (let ((eq (string-index tok #\=)))
                                  (if (not eq)
                                      (stream-error 'bad-format)
                                      (cons (string->symbol (string-trim-right (substring tok 0 eq)))
                                            (unquote-value (substring tok (+ eq 1) (string-length tok)))))))
                              (cdr toks))))
              (values name attrs self?)))))

    ;; 扫描 '<tag ...>'；返回 (values end inner) 或 #f（半包）
    (define (scan-tag s start)
      (let ((len (string-length s)))
        (let loop ((i (+ start 1)) (q #f))
          (cond
            ((>= i len) (values #f #f))
            (else
             (let ((c (string-ref s i)))
               (cond
                 (q (loop (+ i 1) (if (char=? c q) #f q)))
                 ((or (char=? c #\') (char=? c #\")) (loop (+ i 1) c))
                 ((char=? c #\>) (values (+ i 1) (substring s (+ start 1) i)))
                 (else (loop (+ i 1) #f)))))))))

    (define (string-index-from s ch start)
      (let ((len (string-length s)))
        (let loop ((i start))
          (cond ((>= i len) #f)
                ((char=? (string-ref s i) ch) i)
                (else (loop (+ i 1)))))))

    (define (check-attrs attrs max)
      (when (> (length attrs) max) (stream-error 'attr-limit)))

    (define (assq-ref key al)
      (let ((p (assq key al))) (if p (cdr p) #f)))

    (define (stream-open attrs domain)
      (let ((to (assq-ref 'to attrs))
            (ver (assq-ref 'version attrs))
            (xmlns (assq-ref 'xmlns attrs)))
        (if (not (and to ver xmlns))
            (stream-error 'bad-format)
            (begin
              (unless (string=? ver "1.0") (stream-error 'bad-format))
              (unless (string=? xmlns "jabber:client") (stream-error 'invalid-namespace))
              (unless (string-ci=? to domain) (stream-error 'host-unknown))
              (let ((id (uuid->string (uuid-v7))))
                (list (cons 'to to) (cons 'version ver)
                      (cons 'xmlns xmlns) (cons 'id id)))))))

    (define (apply-stream-open! parser attrs)
      (let ((h (stream-open attrs (limit-domain (parser-limits parser)))))
        (stream-id-set! parser (assq-ref 'id h))
        (stream-to-set! parser (assq-ref 'to h))
        (stream-version-set! parser (assq-ref 'version h))
        (stream-xmlns-set! parser (assq-ref 'xmlns h))
        (stream-open-count-set! parser (+ (stream-open-count parser) 1))))

    ;; step-tag：处理下一个标签，返回 (values end new-depth) 或 #f
    (define (step-tag s lt depth max-depth max-attrs)
      (let ((rest (substring s lt (string-length s))))
        (cond
          ((starts-with? rest "<!--") (stream-error 'comment-forbidden))
          ((starts-with? rest "<?") (stream-error 'pi-forbidden))
          ((starts-with? rest "<!") (stream-error 'dtd-forbidden))
          (else
           (let-values (((e inner) (scan-tag s lt)))
             (if (not e)
                 (values #f #f)
                 (if (char=? (string-ref inner 0) #\/)
                     (values e (- depth 1))
                     (let-values (((n attrs self?) (parse-tag-inner inner)))
                       (check-attrs attrs max-attrs)
                       (let ((d (+ depth 1)))
                         (when (> d max-depth) (stream-error 'depth-limit))
                         (values e (if self? depth d)))))))))))

    (define (extract-element parser s)
      (let* ((lim (parser-limits parser))
             (max-depth (limit-max-depth lim))
             (max-attrs (limit-max-attrs lim))
             (max-bytes (limit-max-stanza-bytes lim)))
        (define (finish end)
          (let ((elem (substring s 0 end)))
            (when (> (bytevector-length (string->utf8 elem)) max-bytes)
              (stream-error 'stanza-too-large))
            (let* ((doc (xml->sxml elem))
                   (stanza (cadr doc)))
              (cons stanza end))))
        (let-values (((end inner) (scan-tag s 0)))
          (if (not end)
              #f
              (let-values (((tagname attrs self?) (parse-tag-inner inner)))
                (check-attrs attrs max-attrs)
                (if self?
                    (finish end)
                    (let loop ((i end) (depth 1))
                      (let ((lt (string-index-from s #\< i)))
                        (if (not lt)
                            #f
                            (let-values (((e d) (step-tag s lt depth max-depth max-attrs)))
                              (cond ((not e) #f)
                                    ((= d 0) (finish e))
                                    (else (loop e d)))))))))))))

    (define (string-drop-left-ws s)
      (let ((len (string-length s)))
        (let loop ((i 0))
          (if (and (< i len) (char-whitespace? (string-ref s i)))
              (loop (+ i 1))
              (substring s i len)))))

    (define (parse-buffer! parser)
      (let loop ((s (parser-buf parser)) (acc '()))
        (cond
          ((string=? s "") (parser-buf-set! parser "") (reverse acc))
          ((char-whitespace? (string-ref s 0)) (loop (string-drop-left-ws s) acc))
          ((starts-with? s "<?xml")
           (let ((q (string-index s #\>)))
             (if q (loop (substring s (+ q 1) (string-length s)) acc)
                 (begin (parser-buf-set! parser s) (reverse acc)))))
          ((starts-with? s "<stream:stream")
           (let-values (((end inner) (scan-tag s 0)))
             (if (not end)
                 (begin (parser-buf-set! parser s) (reverse acc))
                 (begin
                   (let-values (((name attrs self?) (parse-tag-inner inner)))
                     (apply-stream-open! parser attrs))
                   (loop (substring s end (string-length s)) acc)))))
          ((starts-with? s "</stream:stream>")
           (stream-close parser)
           (loop (substring s 16 (string-length s)) acc))
          ((starts-with? s "<!--") (stream-error 'comment-forbidden))
          ((starts-with? s "<?") (stream-error 'pi-forbidden))
          ((starts-with? s "<!") (stream-error 'dtd-forbidden))
          ((char=? (string-ref s 0) #\<)
           (let ((r (extract-element parser s)))
             (if (not r)
                 (begin (parser-buf-set! parser s) (reverse acc))
                 (let ((xml (car r)) (end (cdr r)))
                   (parser-queue-set! parser (append (parser-queue parser) (list xml)))
                   (loop (substring s end (string-length s)) (cons xml acc))))))
          (else (loop (substring s 1 (string-length s)) acc)))))

    (define (feed! parser bv)
      (unless (stream-parser? parser) (error "feed!: expected stream parser" parser))
      (unless (bytevector? bv) (error "feed!: expected bytevector" bv))
      (unless (utf8-valid? bv) (stream-error 'invalid-utf8))
      (parser-buf-set! parser (string-append (parser-buf parser) (utf8->string bv)))
      (parse-buffer! parser))

    (define (next-stanza parser)
      (let ((q (parser-queue parser)))
        (if (null? q) #f
            (begin (parser-queue-set! parser (cdr q)) (car q)))))

    (define (reset-parser! parser)
      (parser-buf-set! parser "")
      (parser-queue-set! parser '())
      (stream-closed-set! parser #f))

    (define (stream-close parser)
      (stream-closed-set! parser #t))))
