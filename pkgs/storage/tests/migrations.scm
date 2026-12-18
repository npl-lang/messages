(import (scheme base)
        (npl test)
        (npl dbi)
        (npl dbi sqlite3)
        (storage db)
        (storage migrations))

(test-begin "storage-migrations")
(let ((st (open-storage 'sqlite3 ":memory:")))
  (test-equal "applied version" 4 (migrate! st))
  (test-equal "idempotent re-migrate" 4 (migrate! st))
  (test-assert "health check" (db-health st))
  (let ((row (dbi-query-one
               (storage-conn st)
               "SELECT COUNT(*) FROM accounts"
               '())))
    (test-equal "accounts table exists" 0 (vector-ref row 0)))
  (let ((row (dbi-query-one
               (storage-conn st)
               "SELECT COUNT(*) FROM schema_migrations"
               '())))
    (test-equal "four migrations recorded" 4 (vector-ref row 0)))
  (close-storage st))
(test-end "storage-migrations")
