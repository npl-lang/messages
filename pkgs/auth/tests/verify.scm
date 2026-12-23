(import (scheme base)
        (npl test)
        (npl binary)
        (auth verify))

(test-begin "auth-verify")

(define verifiers
  (list (cons 'plain (lambda (u p)
                       (and (string=? u "alice") (string=? p "s3cret"))))
        (cons 'scram (lambda (az ac cred)
                       (and (string=? az "alice") (string=? ac "alice")
                            (string=? cred "valid-scram"))))
        (cons 'external (lambda (az ac cred)
                          (and (string=? az "alice") (string=? ac "alice")
                               (string=? cred "client-cert"))))))

;; TC-AUTH-031 机制→验证子分派
(test-equal "TC-AUTH-031 PLAIN dispatch" #t
            (verify-auth "PLAIN" "" "alice" "s3cret" verifiers))
(test-equal "TC-AUTH-031 SCRAM-SHA-256 dispatch" #t
            (verify-auth "SCRAM-SHA-256" "" "alice" "valid-scram" verifiers))
(test-equal "TC-AUTH-031 SCRAM-SHA-256-PLUS dispatch" #t
            (verify-auth "SCRAM-SHA-256-PLUS" "" "alice" "valid-scram" verifiers))
(test-equal "TC-AUTH-031 SCRAM-SHA-1 dispatch" #t
            (verify-auth "SCRAM-SHA-1" "" "alice" "valid-scram" verifiers))
(test-equal "TC-AUTH-031 EXTERNAL dispatch" #t
            (verify-auth "EXTERNAL" "" "alice" "client-cert" verifiers))
(test-equal "TC-AUTH-031 PLAIN credential helper" #t
            (verify-plain-credential
              (base64-encode
                (string->utf8 (string-append (string (integer->char 0))
                                             "alice" (string (integer->char 0))
                                             "s3cret")))
              (lambda (u p) (and (string=? u "alice") (string=? p "s3cret")))))

;; TC-AUTH-032 authzid 与 authcid 不一致
(test-equal "TC-AUTH-032 authzid mismatch" 'invalid-authzid
            (verify-auth "PLAIN" "bob" "alice" "s3cret" verifiers))
(test-equal "TC-AUTH-032 authzid mismatch in PLAIN blob" 'invalid-authzid
            (verify-plain-credential
              (base64-encode
                (string->utf8 (string-append
                                             "bob" (string (integer->char 0))
                                             "alice" (string (integer->char 0))
                                             "s3cret")))
              (lambda (u p) #t)))
(test-equal "TC-AUTH-032 empty authzid normalizes" "alice"
            (authzid-normalize "" "alice"))

;; TC-AUTH-033 各类失败统一 not-authorized
(test-equal "TC-AUTH-033 unknown user" 'not-authorized
            (verify-auth "PLAIN" "" "nobody" "s3cret" verifiers))
(test-equal "TC-AUTH-033 wrong password" 'not-authorized
            (verify-auth "PLAIN" "" "alice" "wrong" verifiers))
(test-equal "TC-AUTH-033 unknown mechanism" 'not-authorized
            (verify-auth "FOO" "" "alice" "s3cret" verifiers))
(test-equal "TC-AUTH-033 malformed PLAIN" 'not-authorized
            (verify-plain-credential
              (base64-encode (string->utf8 "alices3cret")) (lambda (u p) #t)))

(test-end "auth-verify")
