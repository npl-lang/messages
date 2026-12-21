(import (scheme base)
        (scheme process-context)
        (npl test)
        (npl dbi)
        (npl dbi sqlite3)
        (npl fs)
        (npl uuid)
        (npl json)
        (storage db)
        (storage dialect)
        (storage repository))

(test-begin "storage-repository")

;; 从 dbi-query-alist 的行里按列名取值（列名可能是符号或字符串）。
(define (row-ref-for-test row key)
  (let ((k (if (symbol? key) (symbol->string key) key)))
    (let loop ((xs row))
      (cond ((null? xs) #f)
            ((string=? (if (symbol? (caar xs)) (symbol->string (caar xs)) (caar xs)) k)
             (cdar xs))
            (else (loop (cdr xs)))))))

;; setup：临时文件库，建一张通用测试表（列覆盖 id/payload/flag/created_at）。
(define (tmp-path)
  (let ((tmp (get-environment-variable "TMPDIR")))
    (string-append (if tmp tmp "/tmp") "/messages-repo-"
                   (uuid->string (uuid-v4)) ".db")))

(define (with-repo-db proc)
  (let ((path (tmp-path)))
    (when (fs-exists? path) (fs-delete-file path))
    (let ((st (open-storage 'sqlite3 path)))
      (dbi-exec (storage-conn st)
                "CREATE TABLE items (id TEXT PRIMARY KEY, payload TEXT, flag INTEGER, created_at INTEGER)")
      (dynamic-wind
        (lambda () #f)
        (lambda () (proc st))
        (lambda ()
          (close-storage st)
          (when (fs-exists? path) (fs-delete-file path)))))))

;; repo-insert! 自动生成 UUID v7 id 与 UTC ms created_at；repo-one 取回。
(with-repo-db
  (lambda (st)
    (let ((before (now-ms))
          (id (repo-insert! st "items" '((payload . "hello") (flag . #t)))))
      (test-equal "TC-STOR-038 id is uuid v7 string" #t (string? id))
      (let ((row (repo-one st "items" (list (cons 'id id)))))
        (test-equal "payload roundtrip" "hello" (row-ref-for-test row "payload"))
        ;; TC-STOR-037 布尔落库为整数 1，int->bool 还原 #t
        (test-equal "TC-STOR-037 flag raw" 1 (row-ref-for-test row "flag"))
        (test-equal "TC-STOR-037 flag restored" #t (int->bool (row-ref-for-test row "flag")))
        ;; TC-STOR-038 created_at 精确整数，落在 now-ms 附近
        (let ((ts (row-ref-for-test row "created_at")))
          (test-assert "TC-STOR-038 created_at integer" (integer? ts))
          (test-assert "TC-STOR-038 created_at near now"
                       (and (>= ts before) (< ts (+ (now-ms) 1000)))))))))

;; repo-update! 改布尔为 #f（落库 0），repo-one 验证。
(with-repo-db
  (lambda (st)
    (let ((id (repo-insert! st "items" '((payload . "x") (flag . #t)))))
      (repo-update! st "items" id '((flag . #f)))
      (let ((row (repo-one st "items" (list (cons 'id id)))))
        (test-equal "TC-STOR-037 flag false raw" 0 (row-ref-for-test row "flag"))
        (test-equal "TC-STOR-037 flag false restored" #f
                    (int->bool (row-ref-for-test row "flag")))))))

;; JSON 以 TEXT 存：alist 序列化为 JSON 字符串，取回可解析。
(with-repo-db
  (lambda (st)
    (let* ((obj '((name . "中文") (n . 42)))
           (id (repo-insert! st "items" (list (cons 'payload obj) (cons 'flag #f)))))
      (let* ((row (repo-one st "items" (list (cons 'id id))))
             (text (row-ref-for-test row "payload"))
             (back (string->json text)))
        (test-equal "JSON text stored" #t (string? text))
        (test-equal "JSON roundtrip name" "中文" (cdr (assq 'name back)))
        (test-equal "JSON roundtrip n" 42 (cdr (assq 'n back)))))))

;; TC-STOR-039 1 MiB 字符串存入取回不截断。
(with-repo-db
  (lambda (st)
    (let* ((big (make-string 1048576 #\a))
           (id (repo-insert! st "items" (list (cons 'payload big) (cons 'flag #f)))))
      (let ((row (repo-one st "items" (list (cons 'id id)))))
        (test-equal "TC-STOR-039 big length" 1048576
                    (string-length (row-ref-for-test row "payload")))
        (test-equal "TC-STOR-039 big content" big
                    (row-ref-for-test row "payload"))))))

;; TC-STOR-035 分页：page=999 空表；page-size=-1 报错 "invalid page size"。
(with-repo-db
  (lambda (st)
    (repo-insert! st "items" '((payload . "a") (flag . #f)))
    (repo-insert! st "items" '((payload . "b") (flag . #f)))
    (test-equal "TC-STOR-035 page 999 empty" '() (repo-list st "items" '() 999 10))
    (let ((cond (test-caught (lambda () (repo-list st "items" '() 0 -1)))))
      (test-assert "TC-STOR-035 invalid page size" (error-object? cond)))))

;; TC-STOR-040 1000 次写入，行数恰 1000、无重复 id、health 真。
(with-repo-db
  (lambda (st)
    (let loop ((i 0))
      (when (< i 1000)
        (repo-insert! st "items" (list (cons 'payload (number->string i)) (cons 'flag #f)))
        (loop (+ i 1))))
    (let ((row (dbi-query-one (storage-conn st)
                              "SELECT COUNT(*) FROM items" '())))
      (test-equal "TC-STOR-040 row count" 1000 (vector-ref row 0)))
    (let ((row (dbi-query-one (storage-conn st)
                              "SELECT COUNT(DISTINCT id) FROM items" '())))
      (test-equal "TC-STOR-040 no duplicate ids" 1000 (vector-ref row 0)))
    (test-equal "TC-STOR-040 health" #t (db-health st))))

(test-end "storage-repository")
