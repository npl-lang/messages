(import (scheme base)
        (npl test)
        (npl dbi)
        (npl dbi sqlite3)
        (npl fs)
        (npl uuid)
        (storage db)
        (storage archive))

(test-begin "storage-archive")

;; 临时文件库（非 :memory:）：验证 migrate! 后的真实归档表与唯一索引。
(define (tmp-db-path)
  (let ((tmp (get-environment-variable "TMPDIR")))
    (string-append (if tmp tmp "/tmp")
                   "/messages-archive-test-"
                   (uuid->string (uuid-v4)) ".db")))

(define (with-archive-db proc)
  (let ((path (tmp-db-path)))
    (when (fs-exists? path) (fs-delete-file path))
    (let ((st (open-storage 'sqlite3 path)))
      (dynamic-wind
        (lambda () #f)
        (lambda () (proc st path))
        (lambda ()
          (close-storage st)
          (when (fs-exists? path) (fs-delete-file path)))))))

(define (pad2 n)
  (if (< n 10) (string-append "0" (number->string n)) (number->string n)))

(define (row-ref-for-test row key)
  (let loop ((xs row))
    (cond ((null? xs) #f)
          ((string=? (if (symbol? (caar xs)) (symbol->string (caar xs)) (caar xs)) key)
           (cdar xs))
          (else (loop (cdr xs))))))

;; TC-STOR-080：20 条归档（2 个 peer、跨 3 个时间窗口）。
(with-archive-db
  (lambda (st path)
    (test-equal "migrated version" 9 (migrate! st))
    (let loop ((i 0))
      (when (< i 20)
        (archive-append! st "alice@localhost"
                         (if (even? i) "bob@localhost" "carol@localhost")
                         "out"
                         (+ 1000 (* 1000 (quotient i 7)))
                         (string-append "<message id='m" (pad2 i) "'/>")
                         (string-append "sid" (pad2 i))
                         "c2s")
        (loop (+ i 1))))
    (let ((all (archive-query st "alice@localhost")))
      (test-equal "TC-STOR-080 all rows" 20 (length (archive-result-rows all)))
      (test-equal "TC-STOR-080 count" 20 (archive-result-count all))
      (test-equal "TC-STOR-080 first" "sid00" (archive-result-first all))
      (test-equal "TC-STOR-080 last" "sid19" (archive-result-last all)))
    ;; peer 过滤：只返回该 peer 的行。
    (let ((bob (archive-query st "alice@localhost" '((peer . "bob@localhost")))))
      (test-equal "TC-STOR-080 peer rows" 10 (length (archive-result-rows bob)))
      (test-equal "TC-STOR-080 peer count" 10 (archive-result-count bob))
      (test-equal "TC-STOR-080 peer filtered" #t
                  (let loop ((xs (archive-result-rows bob)))
                    (if (null? xs) #t
                        (and (string=? (row-ref-for-test (car xs) "peer") "bob@localhost")
                             (loop (cdr xs)))))))
    ;; 时间窗口：窗口外 0 条，窗口内精确条数。
    (let ((outside (archive-query st "alice@localhost" '((from . 9000) (to . 9999)))))
      (test-equal "TC-STOR-080 window outside rows" 0 (length (archive-result-rows outside)))
      (test-equal "TC-STOR-080 window outside count" 0 (archive-result-count outside))
      (test-equal "TC-STOR-080 empty first" #f (archive-result-first outside))
      (test-equal "TC-STOR-080 empty last" #f (archive-result-last outside)))
    (let ((mid (archive-query st "alice@localhost" '((from . 2000) (to . 2000)))))
      (test-equal "TC-STOR-080 window 2000" 7 (length (archive-result-rows mid))))
    ;; RSM：max 分页、before、after、index 的 first/last/count 精确。
    (let ((p0 (archive-query st "alice@localhost" '((max . 5)))))
      (test-equal "TC-STOR-080 max rows" 5 (length (archive-result-rows p0)))
      (test-equal "TC-STOR-080 max first" "sid00" (archive-result-first p0))
      (test-equal "TC-STOR-080 max last" "sid04" (archive-result-last p0))
      (test-equal "TC-STOR-080 max count" 20 (archive-result-count p0)))
    (let ((bef (archive-query st "alice@localhost" '((max . 5) (before . "sid10")))))
      (test-equal "TC-STOR-080 before rows" 5 (length (archive-result-rows bef)))
      (test-equal "TC-STOR-080 before first" "sid05" (archive-result-first bef))
      (test-equal "TC-STOR-080 before last" "sid09" (archive-result-last bef))
      (test-equal "TC-STOR-080 before excludes anchor" #f
                  (let loop ((xs (archive-result-rows bef)))
                    (if (null? xs) #f
                        (or (string=? (row-ref-for-test (car xs) "stanza_id") "sid10")
                            (loop (cdr xs))))))
      (test-equal "TC-STOR-080 before count" 20 (archive-result-count bef)))
    (let ((idx (archive-query st "alice@localhost" '((max . 5) (index . 10)))))
      (test-equal "TC-STOR-080 index rows" 5 (length (archive-result-rows idx)))
      (test-equal "TC-STOR-080 index first" "sid10" (archive-result-first idx))
      (test-equal "TC-STOR-080 index last" "sid14" (archive-result-last idx)))
    (let ((aft (archive-query st "alice@localhost" '((max . 5) (after . "sid14")))))
      (test-equal "TC-STOR-080 after rows" 5 (length (archive-result-rows aft)))
      (test-equal "TC-STOR-080 after first" "sid15" (archive-result-first aft))
      (test-equal "TC-STOR-080 after last" "sid19" (archive-result-last aft)))
    ;; 重复 stanza_id：第二次插入必须抛唯一约束错误，且行数不变（不静默吞掉）。
    (let ((cond (test-caught
                  (lambda ()
                    (archive-append! st "alice@localhost" "bob@localhost" "out"
                                     1000 "<message/>" "sid00" "c2s")))))
      ;; (npl dbi) 抛 <dbi-error> 结构化条件（非 R7RS error-object?），
      ;; 且唯一冲突带非空 constraint。
      (test-assert "TC-STOR-080 duplicate stanza_id raises"
                   (and cond (dbi-error? cond) (dbi-error-constraint cond) #t)))
    (test-equal "TC-STOR-080 row count unchanged" 20
                (archive-result-count (archive-query st "alice@localhost")))
    ;; 缺省 stanza_id 由服务端生成 UUID v7（可排序锚点，不与客户端 id 混用）。
    (let ((sid (archive-append! st "alice@localhost" "bob@localhost" "out"
                                4000 "<message/>")))
      (test-equal "TC-STOR-080 generated sid length" 36 (string-length sid))
      (test-equal "TC-STOR-080 generated sid is uuid v7" #\7 (string-ref sid 14)))
    (test-equal "TC-STOR-080 health" #t (db-health st))))

(test-end "storage-archive")
