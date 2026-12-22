(import (scheme base)
        (scheme process-context)
        (npl test)
        (npl dbi)
        (npl dbi sqlite3)
        (npl binary)
        (npl fs)
        (npl uuid)
        (npl string)
        (storage db)
        (auth account)
        (auth scram-store))

(test-begin "auth-scram-store")

(define (tmp-path)
  (let ((tmp (get-environment-variable "TMPDIR")))
    (string-append (if tmp tmp "/tmp") "/messages-scram-"
                   (uuid->string (uuid-v4)) ".db")))

(define (col-of row name)
  (let loop ((xs row))
    (cond ((null? xs) #f)
          ((string=? (if (symbol? (caar xs)) (symbol->string (caar xs)) (caar xs))
                     name)
           (cdar xs))
          (else (loop (cdr xs))))))

(define (with-auth-db proc)
  (let ((path (tmp-path)))
    (when (fs-exists? path) (fs-delete-file path))
    (let ((st (open-storage 'sqlite3 path)))
      (migrate! st)
      (dynamic-wind
        (lambda () #f)
        (lambda () (proc st))
        (lambda ()
          (close-storage st)
          (when (fs-exists? path) (fs-delete-file path)))))))

;; TC-AUTH-027 RFC 5802 §5 向量（SHA-1，user / pencil / salt QSXCR+... / 4096）
(call-with-values
  (lambda ()
    (derive-keys "SCRAM-SHA-1" "pencil"
                 (base64-decode "QSXCR+Q6sek8bf92") 4096))
  (lambda (salted client-key stored-key server-key)
    (test-equal "TC-AUTH-027 SaltedPassword"
                "HZbuOlKbWl+eR8AfIposuKbhX30=" (base64-encode salted))
    (test-equal "TC-AUTH-027 ClientKey"
                "4jTEe/bDZpbdbYUrmaqiuiZVVyg=" (base64-encode client-key))
    (test-equal "TC-AUTH-027 StoredKey"
                "6dlGYMOdZcOPutkcNY8U2g7vK9Y=" (base64-encode stored-key))
    (test-equal "TC-AUTH-027 ServerKey"
                "D+CSWLOshSulAsxiupA+qs2/fTE=" (base64-encode server-key))))

;; RFC 7677 §3 SHA-256 向量
(call-with-values
  (lambda ()
    (derive-keys "SCRAM-SHA-256" "pencil"
                 (base64-decode "W22ZaJ0SNY7soEsUEjb6gQ==") 4096))
  (lambda (salted client-key stored-key server-key)
    (test-equal "TC-XMPP-075 SaltedPassword"
                "xKSVEDI6tPlSysH6mUQZOeeOp01r6B3fcJbodRPcYV0=" (base64-encode salted))
    (test-equal "TC-XMPP-075 ClientKey"
                "pg/JI9Z+hkSpLRa5btpe9GVrDHJcSEN0viVTVXaZbos="
                (base64-encode client-key))
    (test-equal "TC-XMPP-075 StoredKey"
                "WG5d8oPm3OtcPnkdi4Uo7BkeZkBFzpcXkuLmtbsT4qY="
                (base64-encode stored-key))
    (test-equal "TC-XMPP-075 ServerKey"
                "wfPLwcE6nTWhTAmQ7tl2KeoiWGPlZqQxSrmfPwDl2dU="
                (base64-encode server-key))))

;; TC-AUTH-028 / 029 / 030：惰性生成、列齐全、无明文、两机制独立
(with-auth-db
  (lambda (st)
    (create-account st "localhost" "alice" "s3cret")
    (test-equal "TC-AUTH-029 no verifier before first SCRAM login" #f
                (scram-verifier-load st "localhost" "alice" "SCRAM-SHA-256"))
    (test-equal "wrong password yields no verifier" #f
                (scram-verifier-store st "localhost" "alice" "bad" "SCRAM-SHA-256"))
    (test-equal "unknown user yields no verifier" #f
                (scram-verifier-store st "localhost" "nobody" "s3cret" "SCRAM-SHA-256"))
    (let ((v256 (scram-verifier-store st "localhost" "alice" "s3cret" "SCRAM-SHA-256")))
      (test-assert "TC-AUTH-029 lazy generation" v256)
      (let ((cnt (dbi-query-one (storage-conn st)
                                "SELECT COUNT(*) FROM scram_credentials" '())))
        (test-equal "TC-AUTH-029 one row" 1 (vector-ref cnt 0)))
      (test-equal "TC-AUTH-028 salt" #t (string? (col-of v256 "salt")))
      (test-equal "TC-AUTH-028 iterations" 4096 (col-of v256 "iterations"))
      (test-equal "TC-AUTH-028 stored_key" 44 (string-length (col-of v256 "stored_key")))
      (test-equal "TC-AUTH-028 server_key" 44 (string-length (col-of v256 "server_key")))
      (test-equal "TC-AUTH-028 mechanism" "SCRAM-SHA-256" (col-of v256 "mechanism"))
      (test-assert "TC-AUTH-028 no plaintext password"
                   (not (string-contains
                          (apply string-append
                                 (map (lambda (p) (if (string? (cdr p)) (cdr p) ""))
                                      v256))
                          "s3cret")))
      ;; 幂等：再次取用不新增行，salt 不变
      (let ((v256b (scram-verifier-store st "localhost" "alice" "s3cret" "SCRAM-SHA-256")))
        (test-equal "TC-AUTH-029 idempotent salt"
                    (col-of v256 "salt") (col-of v256b "salt")))
      ;; TC-AUTH-030 SHA-1 独立成行
      (let ((v1 (scram-verifier-store st "localhost" "alice" "s3cret" "SCRAM-SHA-1")))
        (test-assert "TC-AUTH-030 SHA-1 row" v1)
        (test-equal "TC-AUTH-030 mechanism" "SCRAM-SHA-1" (col-of v1 "mechanism"))
        (test-assert "TC-AUTH-030 distinct salt"
                     (not (string=? (col-of v256 "salt") (col-of v1 "salt"))))
        (test-equal "TC-AUTH-030 two rows" 2
                    (vector-ref (dbi-query-one (storage-conn st)
                                  "SELECT COUNT(*) FROM scram_credentials" '()) 0))))))

(test-end "auth-scram-store")
