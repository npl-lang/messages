(define-library (xmpp jid)
  ;; JID 全量（T-XMPP-003 / I2 T-XMPP-009）：RFC 7622 PRECIS UsernameCaseMapped /
  ;; OpaqueString + IDNA2008 UTS#46 非过渡映射（上游 (npl precis)/(npl idna)）。
  (export jid? string->jid jid->string jid-bare jid-full jid-domain
          jid-localpart jid-resource jid=? valid-jid? valid-domain?
          idna-to-ascii precis-prepare)
  (import (scheme base)
          (scheme char)
          (npl binary)
          (npl string)
          (npl idna)
          (rename (npl precis) (precis-prepare npl-precis-prepare)))
  (begin
    (define-record-type <jid>
      (%make-jid localpart domain resource) jid?
      (localpart jid-localpart)
      (domain jid-domain)
      (resource jid-resource))

    ;; precis-prepare : 'UsernameCaseMapped | 'OpaqueString | ... -> string
    (define (precis-prepare profile s)
      (npl-precis-prepare
        (case profile
          ((UsernameCaseMapped) 'username)
          ((OpaqueString) 'opaque)
          (else profile))
        s))

    ;; 去掉尾点并做 IDNA UTS#46 非过渡映射（straße.de -> xn--strae-oqa.de）。
    (define (idna-to-ascii domain)
      (unless (string? domain) (error "idna-to-ascii: expected string" domain))
      (let* ((trimmed (if (and (> (string-length domain) 0)
                               (char=? (string-ref domain (- (string-length domain) 1)) #\.))
                          (substring domain 0 (- (string-length domain) 1))
                          domain)))
        (domain->ascii trimmed)))

    (define (split-on s ch)
      (let ((n (string-length s)))
        (let loop ((i 0) (start 0) (acc '()))
          (cond ((= i n) (reverse (cons (substring s start n) acc)))
                ((char=? (string-ref s i) ch)
                 (loop (+ i 1) (+ i 1) (cons (substring s start i) acc)))
                (else (loop (+ i 1) start acc))))))

    (define (valid-domain? domain)
      (and (string? domain)
           (> (string-length domain) 0)
           (guard (_ (else #f))
             (let* ((ascii (idna-to-ascii domain))
                    (bytes (bytevector-length (string->utf8 domain)))
                    (labels (split-on ascii #\.)))
               (and (<= bytes 253)
                    (pair? labels)
                    (let check ((ls labels))
                      (if (null? ls)
                          #t
                          (let* ((label (car ls))
                                 (lb (bytevector-length (string->utf8 label)))
                                 (ok (and (> lb 0) (<= lb 63)
                                          (char-alphabetic? (string-ref label 0))
                                          (let loop ((i 0))
                                            (cond ((= i (string-length label)) #t)
                                                  ((or (char-alphabetic? (string-ref label i))
                                                       (char-numeric? (string-ref label i))
                                                       (char=? (string-ref label i) #\-))
                                                   (loop (+ i 1)))
                                                  (else #f))))))
                            (and ok (check (cdr ls)))))))))))

    (define (valid-localpart? lp)
      (and (string? lp) (> (string-length lp) 0)))

    ;; string->jid : "local@domain/resource" -> jid（RFC 7622 规范化）
    (define (string->jid s)
      (let* ((slash (string-index s #\/))
             (bare (if slash (substring s 0 slash) s))
             (resource (if slash (substring s (+ slash 1) (string-length s)) #f))
             (at (string-index bare #\@))
             (local (if at (substring bare 0 at) bare))
             (domain (if at (substring bare (+ at 1) (string-length bare)) bare)))
        (unless (and (valid-localpart? local) (valid-domain? domain))
          (error "string->jid: invalid JID" s))
        (%make-jid (precis-prepare 'UsernameCaseMapped local)
                   (idna-to-ascii domain)
                   (if resource
                       (if (= (string-length resource) 0)
                           (error "string->jid: empty resource" s)
                           (precis-prepare 'OpaqueString resource))
                       #f))))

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
