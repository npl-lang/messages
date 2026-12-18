(import (scheme base)
        (npl test)
        (npl fs)
        (npl string))

;; T-CI-001 的结构断言（真实命令行为由 scripts/test-check.sh 验证）。
(test-begin "ci-gate")

(test-assert "TC-CI-001 check.sh exists" (fs-exists? "scripts/check.sh"))

(define check-src (read-file-string "scripts/check.sh"))

(test-assert "TC-CI-001 includes npl pkg check"
             (and (string-contains check-src "pkg check") #t))
(test-assert "TC-CI-002 includes npl build --lib"
             (and (string-contains check-src "build --lib") #t))
(test-assert "TC-CI-003 includes npl test"
             (and (string-contains check-src "test") #t))
(test-assert "TC-CI-014 supports --locked via NPL_FLAGS"
             (and (string-contains check-src "NPL_FLAGS") #t))

(test-end "ci-gate")
