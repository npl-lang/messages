(import (scheme base)
        (scheme process-context)
        (npl test)
        (npl dbi)
        (npl dbi sqlite3)
        (npl fs)
        (npl uuid)
        (npl string)
        (storage db)
        (auth account))

(test-begin "auth-account")

(define (tmp-path)
  (let ((tmp (get-environment-variable "TMPDIR")))
    (string-append (if tmp tmp "/tmp") "/messages-auth-"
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

;; TC-AUTH-001 创建 alice：accounts 1 行、account_credentials 1 行、哈希 $argon2id$ 开头且不含口令
(with-auth-db
  (lambda (st)
    (let ((id (create-account st "localhost" "alice" "s3cret")))
      (test-equal "TC-AUTH-001 id uuid v7" #t (string? id))
      (let ((row (dbi-query-one (storage-conn st)
                                "SELECT COUNT(*) FROM accounts" '())))
        (test-equal "TC-AUTH-001 accounts 1 row" 1 (vector-ref row 0)))
      (let ((row (dbi-query-one (storage-conn st)
                                "SELECT COUNT(*) FROM account_credentials" '())))
        (test-equal "TC-AUTH-001 credentials 1 row" 1 (vector-ref row 0)))
      (let ((row (dbi-query-one (storage-conn st)
                                "SELECT argon2_hash FROM account_credentials" '())))
        (let ((hash (vector-ref row 0)))
          (test-assert "TC-AUTH-001 hash prefix" (string-prefix? "$argon2id$" hash))
          (test-assert "TC-AUTH-001 hash excludes plaintext"
                       (not (string-contains hash "s3cret")))))

      ;; TC-AUTH-002 正确/错误口令
      (test-equal "TC-AUTH-002 verify correct" #t (verify-password st "localhost" "alice" "s3cret"))
      (test-equal "TC-AUTH-002 verify wrong" #f (verify-password st "localhost" "alice" "wrong"))

      ;; TC-AUTH-004 account-by-username 字段
      (let ((acct (account-by-username st "localhost" "alice")))
        (test-assert "TC-AUTH-004 found" acct)
        (test-equal "TC-AUTH-004 domain" "localhost" (col-of acct "domain"))
        (test-equal "TC-AUTH-004 username" "alice" (col-of acct "username"))
        (test-equal "TC-AUTH-004 kind" "human" (col-of acct "kind"))
        (test-equal "TC-AUTH-004 status" "active" (col-of acct "status"))
        (let ((ts (col-of acct "created_at")))
          (test-assert "TC-AUTH-004 created_at ms" (and (integer? ts) (> ts 1700000000000))))))))

;; TC-AUTH-003 重复用户名抛唯一约束错误，无第二行
(with-auth-db
  (lambda (st)
    (create-account st "localhost" "alice" "s3cret")
    (let ((cond (test-caught (lambda () (create-account st "localhost" "alice" "other")))))
      (test-assert "TC-AUTH-003 is dbi-error" (dbi-error? cond))
      (test-assert "TC-AUTH-003 constraint non-empty"
                   (and (dbi-error? cond) (dbi-error-constraint cond)))
      (test-equal "TC-AUTH-003 SQLSTATE 23505" "23505" (dbi-error-sqlstate cond)))
    (let ((row (dbi-query-one (storage-conn st)
                              "SELECT COUNT(*) FROM accounts" '())))
      (test-equal "TC-AUTH-003 still 1 account" 1 (vector-ref row 0)))
    (let ((row (dbi-query-one (storage-conn st)
                              "SELECT COUNT(*) FROM account_credentials" '())))
      (test-equal "TC-AUTH-003 still 1 credential" 1 (vector-ref row 0)))))

;; 未知用户验证返回 #f
(with-auth-db
  (lambda (st)
    (test-equal "unknown user verify #f" #f
                (verify-password st "localhost" "nobody" "x"))))

(test-end "auth-account")
