(import (scheme base)
        (npl test)
        (npl dbi)
        (npl dbi sqlite3)
        (npl fs)
        (npl uuid)
        (npl string)
        (storage db)
        (storage migrations))

(test-begin "storage-migrations")

;; ---------------------------------------------------------------------------
;; setup / teardown 工具：每个用例在独立的临时文件库上跑，跑完关闭并删除。
;; 用临时文件（非 :memory:）以同时验证「关闭后重开」的持久化语义。
;; ---------------------------------------------------------------------------
(define (tmp-db-path)
  (let ((tmp (get-environment-variable "TMPDIR")))
    (string-append (if tmp tmp "/tmp")
                   "/messages-mig-test-"
                   (uuid->string (uuid-v4)) ".db")))

(define (with-fresh-db proc)
  (let ((path (tmp-db-path)))
    (when (fs-exists? path) (fs-delete-file path))
    (let ((st (open-storage 'sqlite3 path)))
      (dynamic-wind
        (lambda () #f)
        (lambda () (proc st path))
        (lambda ()
          (close-storage st)
          (when (fs-exists? path) (fs-delete-file path)))))))

;; ---------------------------------------------------------------------------
;; TC-STOR-001 / TC-SCHEMA-001：首次迁移返回 5，二次幂等返回 5。
;; ---------------------------------------------------------------------------
(with-fresh-db
  (lambda (st path)
    (test-equal "applied version" 9 (migrate! st))
    (test-equal "idempotent re-migrate" 9 (migrate! st))
    (test-equal "store-version=9" 9 (store-version st))
    (test-assert "health check" (db-health st))))

;; ---------------------------------------------------------------------------
;; TC-STOR-002：5 张表 + 索引存在；版本表恰 5 行。
;; ---------------------------------------------------------------------------
(with-fresh-db
  (lambda (st path)
    (migrate! st)
    (let ((row (dbi-query-one (storage-conn st)
                              "SELECT COUNT(*) FROM schema_migrations" '())))
      (test-equal "nine migrations recorded" 9 (vector-ref row 0)))
    (let ((row (dbi-query-one (storage-conn st)
                              "SELECT name FROM schema_migrations WHERE version = 9" '())))
      (test-equal "version=9 name" "sm_states" (vector-ref row 0)))
    (let ((row (dbi-query-one (storage-conn st)
                              "SELECT COUNT(*) FROM accounts" '())))
      (test-equal "accounts table exists" 0 (vector-ref row 0)))
    (let ((row (dbi-query-one (storage-conn st)
                              "SELECT COUNT(*) FROM account_credentials" '())))
      (test-equal "account_credentials table exists" 0 (vector-ref row 0)))
    (let ((row (dbi-query-one (storage-conn st)
                              "SELECT COUNT(*) FROM jobs" '())))
      (test-equal "jobs table exists" 0 (vector-ref row 0)))
    (let ((row (dbi-query-one (storage-conn st)
                              "SELECT COUNT(*) FROM audit_log" '())))
      (test-equal "audit_log table exists" 0 (vector-ref row 0)))
    ;; jobs_ready_idx 索引通过 SQLite 元数据表验证。
    (let ((row (dbi-query-one (storage-conn st)
                              "SELECT COUNT(*) FROM sqlite_master WHERE type='index' AND name='jobs_ready_idx'"
                              '())))
      (test-equal "jobs_ready_idx exists" 1 (vector-ref row 0)))))

;; ---------------------------------------------------------------------------
;; TC-SCHEMA-001：account_credentials 列结构（id, account_id, argon2_hash, created_at）。
;; ---------------------------------------------------------------------------
(with-fresh-db
  (lambda (st path)
    (migrate! st)
    ;; PRAGMA table_info 返回 (cid name type notnull dflt_value pk) 行。
    (let* ((rows (dbi-query (storage-conn st)
                            "PRAGMA table_info(account_credentials)" '()))
           (cols (map (lambda (r) (vector-ref r 1)) rows)))
      (test-assert "has id" (member "id" cols))
      (test-assert "has account_id" (member "account_id" cols))
      (test-assert "has argon2_hash" (member "argon2_hash" cols))
      (test-assert "has created_at" (member "created_at" cols))
      (test-equal "column count" 4 (length cols)))))

;; ---------------------------------------------------------------------------
;; TC-STOR-003：db-health / migrations-up-to / migration-list 版本序列。
;; ---------------------------------------------------------------------------
(with-fresh-db
  (lambda (st path)
    (migrate! st)
    (let ((up2 (migrations-up-to 2)))
      (test-equal "migrations-up-to 2 length" 2 (length up2))
      (test-equal "migrations-up-to 2 versions" '(1 2)
                  (map migration-version up2)))
    (test-equal "migration-list versions" '(1 2 3 4 5 6 7 8 9)
                (map migration-version (migration-list)))
    (test-equal "migration-list names"
                '("schema_migrations" "accounts" "jobs" "audit_log" "account_credentials"
                 "scram_credentials" "offline_messages" "archive_messages" "sm_states")
                (map migration-name (migration-list)))
    (test-assert "0005 SQL mentions account_credentials"
                 (string-contains-ci (migration-sql (list-ref (migration-list) 4))
                                      "account_credentials"))))

;; ---------------------------------------------------------------------------
;; 迁移 teardown：关闭后重开同一文件库，版本保持 9、不重复执行迁移；删除文件后
;; 再打开得到干净库（再次 migrate! 仍返回 9）。
;; ---------------------------------------------------------------------------
(let ((path (tmp-db-path)))
  (when (fs-exists? path) (fs-delete-file path))
  (let ((st1 (open-storage 'sqlite3 path)))
    (test-equal "first migrate on fresh file" 9 (migrate! st1))
    (close-storage st1))
  ;; 重开：版本保持 5，schema_migrations 仍 9 行。
  (let ((st2 (open-storage 'sqlite3 path)))
    (test-equal "reopen version" 9 (store-version st2))
    (test-equal "reopen re-migrate idempotent" 9 (migrate! st2))
    (let ((row (dbi-query-one (storage-conn st2)
                              "SELECT COUNT(*) FROM schema_migrations" '())))
      (test-equal "no duplicate rows after reopen" 9 (vector-ref row 0)))
    (close-storage st2))
  ;; teardown：删库文件后干净重建。
  (fs-delete-file path)
  (let ((st3 (open-storage 'sqlite3 path)))
    (test-equal "fresh db after teardown" 0 (store-version st3))
    (test-equal "re-migrate after teardown" 9 (migrate! st3))
    (close-storage st3))
  (when (fs-exists? path) (fs-delete-file path)))

(test-end "storage-migrations")
