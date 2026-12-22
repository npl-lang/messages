(import (scheme base)
        (scheme cxr)
        (npl test)
        (npl fs)
        (storage gen-migrations)
        (storage migration-data))

(test-begin "storage-gen-migrations")

;; ---------------------------------------------------------------------------
;; TC-STOR-015 生成脚本辅助函数
;; ---------------------------------------------------------------------------
(test-equal "TC-STOR-015 ends-with? true" #t
            (ends-with? "0005_account_credentials.sql" ".sql"))
(test-equal "TC-STOR-015 ends-with? false" #f
            (ends-with? "0005_account_credentials.scm" ".sql"))
(test-equal "TC-STOR-015 sql-files count" 9 (length (sql-files)))
(test-equal "TC-STOR-015 version<?" #t (version<? '(1 "a" "x") '(2 "b" "y")))
(let ((shuffled (list '(7 "g" "x") '(3 "c" "x") '(1 "a" "x") '(5 "e" "x")
                      '(9 "i" "x") '(2 "b" "x") '(8 "h" "x") '(4 "d" "x") '(6 "f" "x"))))
  (test-equal "TC-STOR-015 sort-entries versions" '(1 2 3 4 5 6 7 8 9)
              (map car (sort-entries shuffled))))

;; ---------------------------------------------------------------------------
;; TC-STOR-014 连续两次 generate! 字节相同；记录数与 SQL 源数一致；无遗漏。
;; ---------------------------------------------------------------------------
;; 备份当前生成物，测试后恢复，避免污染仓库。
(define backup (read-file-bytevector output-path))

(define (snapshot) (read-file-bytevector output-path))

(generate!)
(define first (snapshot))
(generate!)
(define second (snapshot))

(test-equal "TC-STOR-014 two generations byte-identical" first second)
(test-equal "TC-STOR-014 generation non-empty" #t (> (bytevector-length first) 0))
(test-equal "TC-STOR-014 migration-records count" 9 (length migration-records))
(test-equal "TC-STOR-014 records == sql files" (length (sql-files))
            (length migration-records))
(test-equal "TC-STOR-014 no sql file omitted"
            '(1 2 3 4 5 6 7 8 9)
            (map car (sort-entries (map entry-from-file (sql-files)))))

;; 恢复原始生成物
(write-file-bytevector output-path backup)

(test-end "storage-gen-migrations")
