(import (scheme base)
        (npl test)
        (npl string)
        (messages cli))

(test-begin "messages-cli")

;; TC-ROOT-011 两种 --config 形式
(let ((c (parse-cli '("--config" "/tmp/c.scm" "-v" "doctor"))))
  (test-equal "TC-ROOT-011 command" "doctor" (cli-command c))
  (test-equal "TC-ROOT-011 config" "/tmp/c.scm" (cli-config-path c))
  (test-equal "TC-ROOT-011 verbose" #t (cli-verbose? c))
  (test-equal "TC-ROOT-011 help" #f (cli-help? c))
  (test-equal "TC-ROOT-011 version" #f (cli-version? c)))
(let ((c (parse-cli '("--config=/tmp/c.scm" "--verbose" "doctor"))))
  (test-equal "TC-ROOT-011 = form command" "doctor" (cli-command c))
  (test-equal "TC-ROOT-011 = form config" "/tmp/c.scm" (cli-config-path c))
  (test-equal "TC-ROOT-011 = form verbose" #t (cli-verbose? c)))

;; TC-ROOT-012 -- 终止、help/version/空参数、usage
(let ((c (parse-cli '("--config" "/tmp/c.scm" "--" "serve" "extra"))))
  (test-equal "TC-ROOT-012 command" "serve" (cli-command c))
  (test-equal "TC-ROOT-012 rest" '("extra") (cli-rest c)))
(let ((c (parse-cli '("-h"))))
  (test-equal "TC-ROOT-012 -h" #t (cli-help? c)))
(let ((c (parse-cli '("-V"))))
  (test-equal "TC-ROOT-012 -V" #t (cli-version? c)))
(let ((c (parse-cli '())))
  (test-equal "TC-ROOT-012 empty command" "help" (cli-command c)))
(test-assert "TC-ROOT-012 usage"
             (string-contains cli-usage "用法: messages [选项] <命令> [参数]"))

;; TC-ROOT-013 未知选项 / --config 无参报错
(let ((cond (test-caught (lambda () (parse-cli '("--bogus"))))))
  (test-assert "TC-ROOT-013 bogus option" (error-object? cond)))
(let ((cond (test-caught (lambda () (parse-cli '("--config"))))))
  (test-assert "TC-ROOT-013 config no arg" (error-object? cond)))

;; T-ROOT-006 admin 子命令与 --password（cmd 后选项进 rest）
(let ((c (parse-cli '("admin" "add-user" "alice" "--password" "s3cret"))))
  (test-equal "T-ROOT-006 admin command" "admin" (cli-command c))
  (test-equal "T-ROOT-006 admin rest"
              '("add-user" "alice" "--password" "s3cret") (cli-rest c)))

(test-end "messages-cli")
