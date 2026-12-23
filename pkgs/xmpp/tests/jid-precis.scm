(import (scheme base)
        (scheme process-context)
        (npl test)
        (npl fs)
        (npl string)
        (rename (npl precis) (precis-error? npl-precis-error?))
        (xmpp jid))


(define (filter pred xs)
  (let loop ((ys xs) (acc '()))
    (cond ((null? ys) (reverse acc))
          ((pred (car ys)) (loop (cdr ys) (cons (car ys) acc)))
          (else (loop (cdr ys) acc)))))

(define (split-on s ch)
  (let ((n (string-length s)))
    (let loop ((i 0) (start 0) (acc '()))
      (cond ((= i n) (reverse (cons (substring s start n) acc)))
            ((char=? (string-ref s i) ch)
             (loop (+ i 1) (+ i 1) (cons (substring s start i) acc)))
            (else (loop (+ i 1) start acc))))))

(define (split-lines s) (split-on s #\newline))
(define (split-pipe s) (split-on s #\|))

(test-begin "xmpp-jid-precis")

;; TC-XMPP-053 / 058 / 061 IDNA2008 UTS#46 非过渡
(test-equal "TC-XMPP-053 strasse" "xn--strae-oqa.de" (idna-to-ascii "straße.de"))
(test-assert "TC-XMPP-061 nontransitional" (not (string=? (idna-to-ascii "straße.de") "strasse.de")))
(test-equal "TC-XMPP-058 trailing dot" "example.com" (idna-to-ascii "EXAMPLE.COM."))

;; TC-XMPP-054 同形字符不合并
(test-equal "TC-XMPP-054 Cyrillic vs Latin" #f
            (jid=? (string->jid "а@example.com")
                   (string->jid "a@example.com")))

;; TC-XMPP-055 / 060 PRECIS 两 profile
(test-equal "TC-XMPP-055 UsernameCaseMapped" "user"
            (precis-prepare 'UsernameCaseMapped "User"))
(test-equal "TC-XMPP-055 OpaqueString" "Resource"
            (precis-prepare 'OpaqueString "Resource"))
(test-equal "TC-XMPP-060 OpaqueString spaces kept" "a  b"
            (precis-prepare 'OpaqueString "a  b"))

;; TC-XMPP-056 空格类字符拒绝
(let ((cond (test-caught
              (lambda () (precis-prepare 'UsernameCaseMapped "a b")))))
  (test-assert "TC-XMPP-056 localpart space rejected" (or (error-object? cond) (npl-precis-error? cond))))

;; TC-XMPP-057 字节长度边界
(test-equal "TC-XMPP-057 label 64 bytes" #f (valid-domain? (make-string 64 #\a)))
(test-equal "TC-XMPP-057 label 63 bytes" #t (valid-domain? (make-string 63 #\a)))
(test-equal "TC-XMPP-057 domain 254 bytes" #f
            (valid-domain? (string-append (make-string 63 #\a) "."
                                          (make-string 63 #\b) "."
                                          (make-string 63 #\c) "."
                                          (make-string 62 #\d))))
(test-equal "TC-XMPP-057 domain 253 bytes" #t
            (valid-domain? (string-append (make-string 63 #\a) "."
                                          (make-string 63 #\b) "."
                                          (make-string 63 #\c) "."
                                          (make-string 61 #\d))))

;; TC-XMPP-059 bidi 规则：混合 RTL 拒绝
(let ((cond (test-caught
              (lambda () (precis-prepare 'UsernameCaseMapped (string-append "a" (string (integer->char 1488)) "b"))))))
  (test-assert "TC-XMPP-059 mixed RTL rejected" (or (error-object? cond) (npl-precis-error? cond))))

;; TC-XMPP-062 全集夹具逐条匹配
(let* ((path "pkgs/xmpp/tests/fixtures/jid-rfc7622.txt")
       (lines (filter (lambda (l) (and (> (string-length l) 0)
                                       (not (char=? (string-ref l 0) #\#))))
                      (split-lines (read-file-string path)))))
  (for-each
    (lambda (line)
      (let ((cols (map string-trim-both (split-pipe line))))
        (let ((j (string->jid (list-ref cols 0))))
          (test-equal (string-append "TC-XMPP-062 localpart " (list-ref cols 0))
                      (list-ref cols 1) (jid-localpart j))
          (test-equal (string-append "TC-XMPP-062 domain " (list-ref cols 0))
                      (list-ref cols 2) (jid-domain j))
          (test-equal (string-append "TC-XMPP-062 resource " (list-ref cols 0))
                      (list-ref cols 3) (or (jid-resource j) "")))))
    lines))

(test-end "xmpp-jid-precis")
