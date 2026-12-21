(define-library (xmpp jid)
  ;; JID 子集（T-XMPP-003）：ASCII 大小写归一（localpart/domain），resource 保留大小写。
  ;; I2 由 T-XMPP-009 接 PRECIS/IDNA 全量。
  (export jid? string->jid jid->string jid-bare jid-full jid-domain
          jid-localpart jid-resource jid=? valid-jid? valid-domain?)
  (import (scheme base)
          (scheme char)
          (npl string))
  (begin
    (define-record-type <jid>
      (%make-jid localpart domain resource) jid?
      (localpart jid-localpart)
      (domain jid-domain)
      (resource jid-resource))

    (define (ascii-downcase s)
      (let ((out (open-output-string)))
        (let loop ((i 0))
          (if (= i (string-length s))
              (get-output-string out)
              (let ((c (string-ref s i)))
                (write-char (if (and (char>=? c #\A) (char<=? c #\Z))
                                (integer->char (+ (char->integer c) 32))
                                c)
                            out)
                (loop (+ i 1)))))))

    (define (valid-domain? domain)
      (and (string? domain)
           (> (string-length domain) 0)
           (<= (string-length domain) 253)
           (let ((labels (split-on domain #\.)))
             (and (pair? labels)
                  (let check ((ls labels))
                    (cond ((null? ls) #t)
                          (else
                           (let ((label (car ls)))
                             (and (> (string-length label) 0)
                                  (<= (string-length label) 63)
                                  (char-alphabetic? (string-ref label 0))
                                  (let loop ((i 0))
                                    (cond ((= i (string-length label)) #t)
                                          ((or (char-alphabetic? (string-ref label i))
                                               (char-numeric? (string-ref label i))
                                               (char=? (string-ref label i) #\-))
                                           (loop (+ i 1)))
                                          (else #f)))
                                  (check (cdr ls)))))))))))

    (define (split-on s ch)
      (let ((n (string-length s)))
        (let loop ((i 0) (start 0) (acc '()))
          (cond ((= i n) (reverse (cons (substring s start n) acc)))
                ((char=? (string-ref s i) ch)
                 (loop (+ i 1) (+ i 1) (cons (substring s start i) acc)))
                (else (loop (+ i 1) start acc))))))

    (define (valid-localpart? lp)
      (and (string? lp)
           (> (string-length lp) 0)
           (let loop ((i 0))
             (cond ((= i (string-length lp)) #t)
                   ((or (char-whitespace? (string-ref lp i))
                        (char=? (string-ref lp i) #\/))
                    #f)
                   (else (loop (+ i 1)))))))

    ;; string->jid : "local@domain/resource" -> jid
    (define (string->jid s)
      (let* ((slash (string-index s #\/))
             (bare (if slash (substring s 0 slash) s))
             (resource (if slash (substring s (+ slash 1) (string-length s)) #f))
             (at (string-index bare #\@))
             (local (if at (substring bare 0 at) bare))
             (domain (if at (substring bare (+ at 1) (string-length bare)) bare)))
        (unless (and (valid-localpart? local) (valid-domain? domain))
          (error "string->jid: invalid JID" s))
        (%make-jid (ascii-downcase local) (ascii-downcase domain) resource)))

    (define (jid->string j)
      (string-append
        (jid-localpart j) "@" (jid-domain j)
        (if (jid-resource j)
            (string-append "/" (jid-resource j))
            "")))

    (define (jid-bare j)
      (string-append (jid-localpart j) "@" (jid-domain j)))

    (define (jid-full j)
      (jid->string j))

    (define (jid=? a b)
      (and (string=? (jid-localpart a) (jid-localpart b))
           (string=? (jid-domain a) (jid-domain b))
           (string=? (or (jid-resource a) "") (or (jid-resource b) ""))))

    (define (valid-jid? s)
      (guard (_ (else #f)) (string->jid s) #t))))
