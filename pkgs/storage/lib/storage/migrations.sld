(define-library (storage migrations)
  ;; 迁移记录的包装层：数据由 (storage migration-data) 提供（生成物）。
  ;; SQL 源文件的唯一事实来源在 pkgs/storage/migrations/*.sql。
  (export migration? migration-version migration-name migration-sql
          migration-list migrations-up-to)
  (import (scheme base)
          (scheme cxr)
          (storage migration-data))
  (begin
    (define-record-type <migration>
      (%make-migration version name sql)
      migration?
      (version migration-version)
      (name migration-name)
      (sql migration-sql))

    (define all-migrations
      (map (lambda (r)
             (%make-migration (car r) (cadr r) (caddr r)))
           migration-records))

    (define (migration-list) all-migrations)

    (define (migrations-up-to n)
      (let loop ((ms all-migrations) (acc '()))
        (cond ((null? ms) (reverse acc))
              ((<= (migration-version (car ms)) n)
               (loop (cdr ms) (cons (car ms) acc)))
              (else (loop (cdr ms) acc)))))))
