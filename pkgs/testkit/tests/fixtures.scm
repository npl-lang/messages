(import (scheme base)
        (scheme process-context)
        (npl test)
        (npl fs)
        (npl uuid)
        (npl string)
        (testkit fixtures))

(test-begin "testkit-fixtures")

(parameterize ((fixture-root "tests/fixtures"))
  ;; TC-TEST-004
  (let ((p (fixture-path "stanza-message.xml"))
        (s (fixture-string "stanza-message.xml")))
    (test-equal "TC-TEST-004 path" "tests/fixtures/stanza-message.xml" p)
    (test-assert "TC-TEST-004 body" (string-contains s "<body>hello bob</body>"))
    (test-equal "TC-TEST-004 bytes match" (string->utf8 s) (read-file-bytevector p)))

  ;; TC-TEST-007 3 个夹具，无 CRLF，UTF-8 一致
  (let* ((names '("stream-valid.xml" "stream-bad-dtd.xml" "stanza-message.xml"))
         (files (fs-list-directory (fixture-root))))
    (test-equal "TC-TEST-007 fixture count" 3 (length files))
    (for-each
      (lambda (n)
        (let ((s (fixture-string n)))
          (test-assert (string-append "TC-TEST-007 no CRLF " n)
                       (not (string-contains s "\r\n")))
          (test-equal (string-append "TC-TEST-007 bytes " n)
                      (string->utf8 s)
                      (read-file-bytevector (fixture-path n)))))
      names))

  ;; TC-TEST-008 不存在 / 路径穿越
  (let ((cond (test-caught (lambda () (fixture-string "nope.xml")))))
    (test-assert "TC-TEST-008 missing fixture" (error-object? cond)))
  (test-equal "TC-TEST-008 traversal path" #f (fixture-path "../package.meta"))
  (let ((cond (test-caught (lambda () (fixture-string "../package.meta")))))
    (test-assert "TC-TEST-008 traversal string" (error-object? cond))))

;; TC-TEST-017 中文夹具（临时目录）
(let* ((tmp (get-environment-variable "TMPDIR"))
       (dir (string-append (if tmp tmp "/tmp") "/messages-fixture-"
                           (uuid->string (uuid-v4))))
       (path (string-append dir "/zh.txt"))
       (zh "你好，世界"))
  (fs-make-directory dir)
  (write-file-string path zh)
  (parameterize ((fixture-root dir))
    (let* ((s (fixture-string "zh.txt"))
           (bv (string->utf8 s)))
      (test-equal "TC-TEST-017 char length" 5 (string-length s))
      (test-equal "TC-TEST-017 byte length" 15 (bytevector-length bv))
      (test-equal "TC-TEST-017 content" zh s)))
  (fs-delete-file path)
  (fs-remove-directory dir))

;; TC-TEST-020 根目录设为仓库根也不允许 ..
(parameterize ((fixture-root "."))
  (let ((cond (test-caught (lambda () (fixture-string "../package.meta")))))
    (test-assert "TC-TEST-020 traversal rejected" (error-object? cond))))

(test-end "testkit-fixtures")
