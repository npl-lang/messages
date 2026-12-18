(define-library (messages app)
  ;; 组装层命令分发：doctor / migrate 已实装，其余阶段命令给出明确提示。
  (export run-app)
  (import (scheme base)
          (scheme write)
          (npl fs)
          (npl crypto)
          (npl tls)
          (npl dbi sqlite3)
          (dbi-postgresql driver)
          (messages cli)
          (messages config)
          (messages context)
          (messages hooks)
          (storage db))
  (begin
    (define (say . xs)
      (for-each display xs)
      (newline))

    (define (check label ok?)
      (say (if ok? "  [OK]   " "  [FAIL] ") label)
      ok?)

    (define (all-true? xs)
      (cond ((null? xs) #t)
            ((car xs) (all-true? (cdr xs)))
            (else #f)))

    (define (with-storage cfg proc)
      (make-directory* (config-data-dir cfg))
      (when (memq (config-driver cfg) '(postgresql postgres))
        (register-postgresql-driver!))
      (let ((st (open-storage (config-driver cfg) (config-dsn cfg))))
        (dynamic-wind
          (lambda () #f)
          (lambda () (proc st))
          (lambda () (close-storage st)))))

    (define (cmd-doctor cfg)
      (say "npl-messages doctor")
      (let* ((results
               (list (check "配置校验" (config-valid? cfg))
                     (check (string-append "域名: " (config-domain cfg))
                            (and (string? (config-domain cfg))
                                 (> (string-length (config-domain cfg)) 0)))
                     (check "密码学原语 (npl crypto)" (crypto-available?))
                     (check "TLS 服务端 (npl tls)" (tls-available?))
                     (check "SQLite 驱动 (npl dbi sqlite3)" (sqlite3-available?))))
             (db-ok
               (guard (_ (else #f))
                 (with-storage cfg
                   (lambda (st)
                     (and (check "数据库连接" (db-health st))
                          (check (string-append "迁移版本: "
                                                (number->string (migrate! st)))
                                 #t)))))))
        (say (if (and (all-true? results) db-ok)
                 "doctor: 全部通过"
                 "doctor: 存在问题"))
        (and (all-true? results) db-ok)))

    (define (cmd-migrate cfg)
      (with-storage cfg
        (lambda (st)
          (let ((v (migrate! st)))
            (say (string-append "迁移完成，当前版本: " (number->string v)))
            #t))))

    (define (cmd-not-ready cmd phase)
      (say (string-append "命令 " cmd " 将在 " phase " 阶段实现。"))
      #t)

    (define (run-app cli)
      (let ((cfg (load-config (cli-config-path cli))))
        (cond
          ((not (config-valid? cfg))
           (say "配置无效：请检查 domain / driver / 端口。")
           #f)
          ((string=? (cli-command cli) "doctor") (cmd-doctor cfg))
          ((string=? (cli-command cli) "migrate") (cmd-migrate cfg))
          ((string=? (cli-command cli) "serve") (cmd-not-ready "serve" "P1"))
          ((string=? (cli-command cli) "worker") (cmd-not-ready "worker" "P0/P7"))
          ((string=? (cli-command cli) "admin") (cmd-not-ready "admin" "P1/P7"))
          (else
           (say (string-append "未知命令: " (cli-command cli)))
           #f))))))
