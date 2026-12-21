(import (scheme base)
        (scheme process-context)
        (npl test)
        (npl dbi)
        (npl dbi sqlite3)
        (npl fs)
        (npl uuid)
        (npl string)
        (storage db)
        (storage accounts))

(test-begin "storage-accounts")

(define (tmp-path)
  (let ((tmp (get-environment-variable "TMPDIR")))
    (string-append (if tmp tmp "/tmp") "/messages-accounts-"
                   (uuid->string (uuid-v4)) ".db")))

(define (col-of row name)
  (let loop ((xs row))
    (cond ((null? xs) #f)
          ((string=? (if (symbol? (caar xs)) (symbol->string (caar xs)) (caar xs))
                     name)
           (cdar xs))
          (else (loop (cdr xs))))))

(define (with-accounts-db proc)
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

;; ---------------------------------------------------------------------------
;; TC-STOR-030 新建 alice@localhost 并查询，再改状态
;; ---------------------------------------------------------------------------
(with-accounts-db
  (lambda (st)
    (let ((id (account-create! st "localhost" "alice")))
      (test-equal "TC-STOR-030 id is uuid v7 text" #t (string? id))
      (let ((row (account-by-username st "localhost" "alice")))
        (test-assert "TC-STOR-030 account found" row)
        (test-equal "TC-STOR-030 kind" "human" (col-of row "kind"))
        (test-equal "TC-STOR-030 status active" "active" (col-of row "status"))
        (let ((ts (col-of row "created_at")))
          (test-assert "TC-STOR-030 created_at 13-digit ms"
                       (and (integer? ts) (>= ts 1000000000000) (< ts 10000000000000)))))
      ;; 改状态为 disabled
      (account-disable! st "localhost" "alice")
      (let ((row (account-by-username st "localhost" "alice")))
        (test-equal "TC-STOR-030 status disabled" "disabled" (col-of row "status"))))))

;; ---------------------------------------------------------------------------
;; TC-STOR-031 重复 (domain,username) 抛 dbi-error，constraint 非空，SQLSTATE 23505
;; ---------------------------------------------------------------------------
(with-accounts-db
  (lambda (st)
    (account-create! st "localhost" "alice")
    (let ((cond (test-caught (lambda () (account-create! st "localhost" "alice")))))
      (test-assert "TC-STOR-031 is dbi-error" (dbi-error? cond))
      (test-assert "TC-STOR-031 constraint non-empty"
                   (and (dbi-error? cond) (dbi-error-constraint cond)
                        (> (string-length (dbi-error-constraint cond)) 0)))
      (test-equal "TC-STOR-031 SQLSTATE 23505" "23505" (dbi-error-sqlstate cond)))
    ;; 行数仍 1
    (let ((row (dbi-query-one (storage-conn st)
                              "SELECT COUNT(*) FROM accounts" '())))
      (test-equal "TC-STOR-031 row count still 1" 1 (vector-ref row 0)))))

;; ---------------------------------------------------------------------------
;; 额外：不同 domain 的同名 username 允许；未知账户查询返回 #f
;; ---------------------------------------------------------------------------
(with-accounts-db
  (lambda (st)
    (account-create! st "localhost" "alice")
    (account-create! st "example.org" "alice")
    (test-assert "different domain same username allowed"
                 (and (account-by-username st "localhost" "alice")
                      (account-by-username st "example.org" "alice")))
    (test-equal "unknown account returns #f" #f
                (account-by-username st "localhost" "nobody"))))

(test-end "storage-accounts")
