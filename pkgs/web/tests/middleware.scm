(import (scheme base)
        (npl test)
        (npl http)
        (web middleware))

(test-begin "web-middleware")
(define req0 (make-http-request "GET" "/"))
(define req-small (make-http-request "POST" "/" '() (string->utf8 "abc")))
(define req-big (make-http-request "POST" "/" '() (string->utf8 "abcdefghij")))
(define ok (lambda (req) (make-http-response 200 "OK" '() "ok")))

(test-equal "plain" 200
            (http-response-status ((wrap-middleware ok '()) req0)))

(let ((limited (wrap-middleware ok (list (body-limit 4)))))
  (test-equal "small body" 200 (http-response-status (limited req-small)))
  (test-equal "big body 413" 413 (http-response-status (limited req-big))))

(let ((limited (wrap-middleware ok (list (rate-limit 1 (lambda (req) "ip"))))))
  (test-equal "first allowed" 200 (http-response-status (limited req0)))
  (test-equal "second blocked" 429 (http-response-status (limited req0))))

(let* ((secured (wrap-middleware ok (list (security-headers))))
       (resp (secured req0)))
  (test-equal "csp" "default-src 'self'"
              (http-header-ref (http-response-headers resp)
                               "Content-Security-Policy")))
(test-end "web-middleware")
