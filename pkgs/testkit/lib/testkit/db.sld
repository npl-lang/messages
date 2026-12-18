(define-library (testkit db)
  ;; 测试数据库：内存 SQLite，自动执行全部迁移。
  (export make-test-db with-test-db)
  (import (scheme base)
          (storage db))
  (begin
    (define (make-test-db)
      (let ((st (open-storage 'sqlite3 ":memory:")))
        (migrate! st)
        st))

    (define (with-test-db proc)
      (let ((st (make-test-db)))
        (dynamic-wind
          (lambda () #f)
          (lambda () (proc st))
          (lambda () (close-storage st)))))))
