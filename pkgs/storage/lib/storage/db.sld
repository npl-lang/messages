(define-library (storage db)
  ;; 存储句柄：打开连接、执行迁移、健康检查。
  (export storage? open-storage close-storage storage-conn storage-dialect
          migrate! store-version db-health)
  (import (scheme base)
          (npl dbi)
          (npl dbi sqlite3)
          (storage dialect)
          (storage migrations))
  (begin
    (define-record-type <storage>
      (%make-storage conn dialect)
      storage?
      (conn storage-conn)
      (dialect storage-dialect))

    (define (open-storage driver dsn)
      (cond
        ((memq driver '(sqlite sqlite3))
         (let ((conn (dbi-open 'sqlite3 dsn)))
           (for-each (lambda (sql) (dbi-exec conn sql)) sqlite-pragmas)
           (%make-storage conn dialect-sqlite)))
        ((memq driver '(postgresql postgres))
         ;; 驱动由组装层调用 (dbi-postgresql driver) 的 register-postgresql-driver! 注册。
         (%make-storage (dbi-open 'postgresql dsn) dialect-postgresql))
        (else
         (error "open-storage: unknown driver" driver))))

    (define (close-storage st)
      (dbi-close (storage-conn st)))

    (define (migration-applied? conn v)
      (let ((row (dbi-query-one
                   conn
                   "SELECT version FROM schema_migrations WHERE version = ?"
                   (list v))))
        (if row #t #f)))

    (define (migrate! st)
      (let ((conn (storage-conn st))
            (ms (migration-list)))
        ;; 先确保元表存在（m1 本身是幂等的 CREATE TABLE IF NOT EXISTS）
        (dbi-exec conn (migration-sql (car ms)))
        (for-each
          (lambda (m)
            (let ((v (migration-version m)))
              (unless (migration-applied? conn v)
                (dbi-with-transaction
                  conn
                  (lambda (c)
                    (dbi-exec c (migration-sql m))
                    (dbi-exec c
                              "INSERT INTO schema_migrations (version,name,applied_at) VALUES (?,?,?)"
                              (list v (migration-name m) (now-ms))))))))
          ms)
        (store-version st)))

    (define (store-version st)
      ;; 未迁移的干净库尚无 schema_migrations 表，版本视为 0（teardown 后重建）。
      (guard (_ (else 0))
        (let ((row (dbi-query-one
                     (storage-conn st)
                     "SELECT COALESCE(MAX(version),0) FROM schema_migrations"
                     '())))
          (if (and row (vector? row) (> (vector-length row) 0))
              (vector-ref row 0)
              0))))

    (define (db-health st)
      (guard (_ (else #f))
        (dbi-query-one (storage-conn st) "SELECT 1" '())
        #t))))
