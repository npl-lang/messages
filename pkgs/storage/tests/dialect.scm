(import (scheme base)
        (scheme process-context)
        (npl test)
        (npl dbi)
        (npl dbi sqlite3)
        (npl fs)
        (npl uuid)
        (storage dialect)
        (storage db))

(test-begin "storage-dialect")

;; TC-STOR-004 四个方言名
(test-equal "TC-STOR-004 sqlite name" dialect-sqlite (dialect-by-name 'sqlite))
(test-equal "TC-STOR-004 sqlite3 name" dialect-sqlite (dialect-by-name 'sqlite3))
(test-equal "TC-STOR-004 postgresql name" dialect-postgresql (dialect-by-name 'postgresql))
(test-equal "TC-STOR-004 postgres name" dialect-postgresql (dialect-by-name 'postgres))
(test-equal "TC-STOR-004 sqlite placeholder" "?" (placeholder dialect-sqlite))
(test-equal "TC-STOR-004 pg placeholder" "$" (placeholder dialect-postgresql))

;; TC-STOR-005 / 006 占位符改写（跳过字符串字面量/转义引号）
(test-equal "TC-STOR-005 sqlite keeps sql" "SELECT ? FROM t"
            (rewrite-placeholders dialect-sqlite "SELECT ? FROM t"))
(test-equal "TC-STOR-005 pg rewrites skips literal"
            "SELECT $1, $2 FROM t WHERE x = 'a?b'"
            (rewrite-placeholders dialect-postgresql
                                  "SELECT ?, ? FROM t WHERE x = 'a?b'"))
(test-equal "TC-STOR-006 no placeholder" "SELECT 1"
            (rewrite-placeholders dialect-postgresql "SELECT 1"))
(test-equal "TC-STOR-006 literal question" "SELECT '?' , $1"
            (rewrite-placeholders dialect-postgresql "SELECT '?' , ?"))
(test-equal "TC-STOR-006 escaped quote" "SELECT 'it''s?' , $1"
            (rewrite-placeholders dialect-postgresql "SELECT 'it''s?' , ?"))

;; TC-STOR-007 upsert
(test-equal "TC-STOR-007 upsert clause"
            "ON CONFLICT (id) DO UPDATE SET a=EXCLUDED.a,b=EXCLUDED.b"
            (upsert-clause '("id") '("a" "b")))

;; TC-STOR-008 布尔往返 + now-ms
(test-equal "TC-STOR-008 bool->int #t" 1 (bool->int #t))
(test-equal "TC-STOR-008 bool->int #f" 0 (bool->int #f))
(test-equal "TC-STOR-008 int->bool 1" #t (int->bool 1))
(test-equal "TC-STOR-008 int->bool 0" #f (int->bool 0))
(test-assert "TC-STOR-008 now-ms exact integer"
             (and (integer? (now-ms)) (> (now-ms) 1700000000000)))

;; TC-STOR-009 sqlite pragmas
(test-equal "TC-STOR-009 pragmas"
            '("PRAGMA foreign_keys=ON"
              "PRAGMA journal_mode=WAL"
              "PRAGMA synchronous=NORMAL"
              "PRAGMA busy_timeout=5000")
            sqlite-pragmas)

;; TC-STOR-010 临时文件库打开后 pragma 生效
(let* ((tmp (get-environment-variable "TMPDIR"))
       (path (string-append (if tmp tmp "/tmp") "/messages-pragma-"
                            (uuid->string (uuid-v4)) ".db")))
  (let ((st (open-storage 'sqlite3 path)))
    (test-equal "TC-STOR-010 journal_mode" "wal"
                (vector-ref (dbi-query-one (storage-conn st)
                                           "PRAGMA journal_mode" '()) 0))
    (test-equal "TC-STOR-010 foreign_keys" 1
                (vector-ref (dbi-query-one (storage-conn st)
                                           "PRAGMA foreign_keys" '()) 0))
    (test-equal "TC-STOR-010 busy_timeout" 5000
                (vector-ref (dbi-query-one (storage-conn st)
                                           "PRAGMA busy_timeout" '()) 0))
    (test-equal "TC-STOR-010 dialect" dialect-sqlite (storage-dialect st))
    (close-storage st))
  (when (fs-exists? path) (fs-delete-file path)))

;; TC-STOR-011 未知驱动/方言报明确 error
(let ((cond (test-caught (lambda () (open-storage 'mysql "x")))))
  (test-assert "TC-STOR-011 unknown driver" (error-object? cond)))
(let ((cond (test-caught (lambda () (dialect-by-name 'oracle)))))
  (test-assert "TC-STOR-011 unknown dialect" (error-object? cond)))

;; TC-STOR-012 关闭后 db-health 返回 #f
(let ((st (open-storage 'sqlite3 ":memory:")))
  (close-storage st)
  (test-equal "TC-STOR-012 health after close" #f (db-health st)))

(test-end "storage-dialect")
