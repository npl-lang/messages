(define-library (messages cli)
  ;; 命令行解析：全局选项 + 子命令。
  (export cli? parse-cli cli-command cli-config-path cli-verbose?
          cli-help? cli-version? cli-rest cli-usage)
  (import (scheme base))
  (begin
    (define-record-type <cli>
      (%make-cli command config-path verbose? help? version? rest)
      cli?
      (command cli-command)
      (config-path cli-config-path)
      (verbose? cli-verbose?)
      (help? cli-help?)
      (version? cli-version?)
      (rest cli-rest))

    (define (starts-with? s prefix)
      (and (>= (string-length s) (string-length prefix))
           (string=? (substring s 0 (string-length prefix)) prefix)))

    (define (parse-cli args)
      (let loop ((xs args)
                 (cmd #f)
                 (path #f)
                 (verbose? #f)
                 (help? #f)
                 (version? #f))
        (cond
          ((null? xs)
           (%make-cli (or cmd "help") path verbose? help? version? '()))
          ((string=? (car xs) "--")
           (%make-cli (or cmd "help") path verbose? help? version? (cdr xs)))
          ((string=? (car xs) "--help")
           (loop (cdr xs) cmd path verbose? #t version?))
          ((or (string=? (car xs) "-h")) (loop (cdr xs) cmd path verbose? #t version?))
          ((string=? (car xs) "--version")
           (loop (cdr xs) cmd path verbose? help? #t))
          ((or (string=? (car xs) "-V")) (loop (cdr xs) cmd path verbose? help? #t))
          ((or (string=? (car xs) "--verbose") (string=? (car xs) "-v"))
           (loop (cdr xs) cmd path #t help? version?))
          ((string=? (car xs) "--config")
           (if (null? (cdr xs))
               (error "--config 需要一个路径参数")
               (loop (cddr xs) cmd (cadr xs) verbose? help? version?)))
          ((starts-with? (car xs) "--config=")
           (loop (cdr xs) cmd (substring (car xs) 9 (string-length (car xs)))
                 verbose? help? version?))
          ((starts-with? (car xs) "-")
           (error (string-append "未知选项: " (car xs))))
          ((not cmd)
           (loop (cdr xs) (car xs) path verbose? help? version?))
          (else
           (%make-cli cmd path verbose? help? version? xs)))))

    (define cli-usage
      (string-append
        "用法: messages [选项] <命令> [参数]\n"
        "\n"
        "命令:\n"
        "  serve      启动 XMPP / HTTP 服务（P1）\n"
        "  migrate    执行数据库迁移\n"
        "  admin      管理操作（P1/P7）\n"
        "  worker     启动后台任务 worker（P0/P7）\n"
        "  doctor     检查配置、数据库与平台能力\n"
        "\n"
        "选项:\n"
        "  --config PATH  指定配置文件（S 表达式）\n"
        "  -v, --verbose  详细输出\n"
        "  -h, --help     显示帮助\n"
        "  -V, --version  显示版本\n"))))
