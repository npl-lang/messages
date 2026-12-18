(import (scheme base)
        (npl test)
        (npl dbi)
        (storage db)
        (testkit db))

(test-begin "testkit-db")
(with-test-db
  (lambda (st)
    (test-assert "healthy" (db-health st))
    (test-equal "version" 4 (store-version st))
    (let ((row (dbi-query-one (storage-conn st)
                              "SELECT COUNT(*) FROM schema_migrations"
                              '())))
      (test-equal "migration rows" 4 (vector-ref row 0)))))
(test-end "testkit-db")
