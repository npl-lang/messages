(import (scheme base) (npl test) (storage dialect))

(test-begin "storage-dialect")
(test-equal "sqlite placeholder" "?" (placeholder dialect-sqlite))
(test-equal "postgresql placeholder" "$" (placeholder dialect-postgresql))
(test-equal "sqlite keeps sql" "SELECT ? FROM t"
           (rewrite-placeholders dialect-sqlite "SELECT ? FROM t"))
(test-equal "postgresql rewrites, skips string literal"
           "SELECT $1, $2 FROM t WHERE x = 'a?b'"
           (rewrite-placeholders dialect-postgresql
                                 "SELECT ?, ? FROM t WHERE x = 'a?b'"))
(test-equal "upsert clause"
           "ON CONFLICT (id) DO UPDATE SET a=EXCLUDED.a,b=EXCLUDED.b"
           (upsert-clause '("id") '("a" "b")))
(test-equal "bool roundtrip" #t (int->bool (bool->int #t)))
(test-end "storage-dialect")
