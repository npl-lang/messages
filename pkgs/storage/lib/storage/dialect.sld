(define-library (storage dialect)
  ;; SQL 方言垫片：可移植 SQL 子集之外的差异集中在这里。
  (export dialect? dialect-name dialect-sqlite dialect-postgresql dialect-by-name
          placeholder rewrite-placeholders upsert-clause
          bool->int int->bool now-ms sqlite-pragmas)
  (import (scheme base)
          (scheme char)
          (scheme write)
          (npl time))
  (begin
    (define-record-type <dialect>
      (%make-dialect name)
      dialect?
      (name dialect-name))

    (define dialect-sqlite (%make-dialect 'sqlite))
    (define dialect-postgresql (%make-dialect 'postgresql))

    (define (dialect-by-name name)
      (cond ((memq name '(sqlite sqlite3)) dialect-sqlite)
            ((memq name '(postgresql postgres)) dialect-postgresql)
            (else (error "dialect-by-name: unknown dialect" name))))

    (define (placeholder d)
      (if (eq? (dialect-name d) 'postgresql) "$" "?"))

    ;; 把可移植 SQL 中的 '?' 改写成 PostgreSQL 的 '$n'，跳过字符串字面量中的 '?'。
    (define (rewrite-placeholders d sql)
      (if (not (eq? (dialect-name d) 'postgresql))
          sql
          (let ((out (open-output-string))
                (len (string-length sql)))
            (let loop ((i 0) (in-string? #f) (n 0))
              (if (>= i len)
                  (get-output-string out)
                  (let ((c (string-ref sql i)))
                    (cond
                      (in-string?
                       (write-char c out)
                       (loop (+ i 1) (if (char=? c #\') #f #t) n))
                      ((char=? c #\')
                       (write-char c out)
                       (loop (+ i 1) #t n))
                      ((char=? c #\?)
                       (display "$" out)
                       (display (number->string (+ n 1)) out)
                       (loop (+ i 1) #f (+ n 1)))
                      (else
                       (write-char c out)
                       (loop (+ i 1) #f n)))))))))

    (define (join-strings xs sep)
      (let loop ((ys xs) (parts '()))
        (if (null? ys)
            (if (null? parts) "" (apply string-append (reverse parts)))
            (loop (cdr ys)
                  (cons (if (null? parts) (car ys) (string-append sep (car ys)))
                        parts)))))

    ;; 两方言都支持 ON CONFLICT DO UPDATE；此处统一生成，避免业务 SQL 分支。
    (define (upsert-clause conflict-cols update-cols)
      (string-append
        "ON CONFLICT (" (join-strings conflict-cols ",") ") DO UPDATE SET "
        (join-strings
          (map (lambda (c) (string-append c "=EXCLUDED." c)) update-cols)
          ",")))

    (define (bool->int b) (if b 1 0))
    (define (int->bool n) (not (= n 0)))

    (define (now-ms)
      (let ((t (current-time time-utc)))
        (+ (* (time-second t) 1000)
           (quotient (time-nanosecond t) 1000000))))

    (define sqlite-pragmas
      '("PRAGMA foreign_keys=ON"
        "PRAGMA journal_mode=WAL"
        "PRAGMA synchronous=NORMAL"
        "PRAGMA busy_timeout=5000"))))
