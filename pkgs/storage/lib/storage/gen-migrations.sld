(define-library (storage gen-migrations)
  ;; 由 pkgs/storage/migrations/*.sql 生成内嵌迁移数据 (storage migration-data)。
  ;; 辅助函数与 generate! 提取为库，供 scripts/gen-migrations.scm 与测试共用
  ;; （T-STOR-001 / TC-STOR-014..015）。
  (export migrations-dir output-path
          ends-with? sql-files entry-from-file version<? insert-sorted
          sort-entries generate!)
  (import (scheme base)
          (scheme cxr)
          (scheme file)
          (scheme write)
          (npl fs))
  (begin
    (define migrations-dir "pkgs/storage/migrations")
    (define output-path "pkgs/storage/lib/storage/migration-data.sld")

    (define (ends-with? s suffix)
      (let ((n (string-length s))
            (m (string-length suffix)))
        (and (>= n m)
             (string=? (substring s (- n m) n) suffix))))

    (define (sql-files)
      (let loop ((xs (fs-list-directory migrations-dir)) (acc '()))
        (cond ((null? xs) acc)
              ((ends-with? (car xs) ".sql") (loop (cdr xs) (cons (car xs) acc)))
              (else (loop (cdr xs) acc)))))

    (define (entry-from-file f)
      (let* ((base (path-basename f))
             (stem-len (- (string-length base) 4))
             (stem (substring base 0 stem-len))
             (version (string->number (substring stem 0 4)))
             (name (substring stem 5 stem-len))
             (path (path-join migrations-dir base)))
        (if version
            (list version name (read-file-string path))
            (error "gen-migrations: invalid migration filename" base))))

    (define (version<? a b) (< (car a) (car b)))

    (define (insert-sorted x xs)
      (cond ((null? xs) (list x))
            ((version<? x (car xs)) (cons x xs))
            (else (cons (car xs) (insert-sorted x (cdr xs))))))

    (define (sort-entries xs)
      (let loop ((xs xs) (acc '()))
        (if (null? xs) acc (loop (cdr xs) (insert-sorted (car xs) acc)))))

    (define (generate!)
      (let ((entries (sort-entries (map entry-from-file (sql-files)))))
        (call-with-output-file output-path
          (lambda (out)
            (display ";; 由 scripts/gen-migrations.scm 从 SQL 源文件生成，请勿手改。\n" out)
            (display "(define-library (storage migration-data)\n" out)
            (display "  (export migration-records)\n" out)
            (display "  (import (scheme base))\n" out)
            (display "  (begin\n" out)
            (display "    (define migration-records\n" out)
            (display "      (list\n" out)
            (for-each
              (lambda (e)
                (display "        (list " out)
                (write (car e) out)
                (display " " out)
                (write (cadr e) out)
                (display "\n             " out)
                (write (caddr e) out)
                (display ")\n" out))
              entries)
            (display "      ))))\n" out)))
        (display (string-append "generated " output-path
                                " with " (number->string (length entries))
                                " migrations\n"))
        #t))))
