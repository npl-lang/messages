(define-library (testkit fixtures)
  ;; 协议夹具文件访问：根目录可用 fixture-root 参数覆盖。
  (export fixture-root fixture-path fixture-string)
  (import (scheme base)
          (npl fs))
  (begin
    (define fixture-root (make-parameter "tests/fixtures"))

    (define (fixture-path name)
      (path-join (fixture-root) name))

    (define (fixture-string name)
      (read-file-string (fixture-path name)))))
