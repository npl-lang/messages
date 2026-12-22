(define-library (testkit fixtures)
  ;; 协议夹具文件访问：根目录可用 fixture-root 参数覆盖；防路径穿越。
  (export fixture-root fixture-path fixture-string)
  (import (scheme base)
          (scheme write)
          (npl fs)
          (npl string))
  (begin
    (define fixture-root (make-parameter "tests/fixtures"))

    (define (safe-fixture-path name)
      (unless (string? name) (error "invalid fixture name" name))
      (when (or (string-contains name "..")
                (string-contains name "/")
                (string-contains name "\\"))
        (error "invalid fixture name" name))
      (path-join (fixture-root) name))

    (define (fixture-path name)
      (let ((p (guard (e (else #f)) (safe-fixture-path name))))
        (if (and p (fs-exists? p)) p #f)))

    (define (fixture-string name)
      (let ((p (safe-fixture-path name)))
        (unless (fs-exists? p) (error "fixture not found" name))
        (read-file-string p)))))
