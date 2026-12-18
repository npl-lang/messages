(define-library (messages app)
  ;; 组装层命令分发：doctor / migrate / serve 已实装。
  (export run-app)
  (import (scheme base)
          (scheme write)
          (npl fs)
          (npl crypto)
          (npl tls)
          (npl http)
          (npl dbi sqlite3)
          (dbi-postgresql driver)
          (messages cli)
          (messages config)
          (messages context)
          (messages hooks)
          (storage db)
          (web router)
          (web middleware)
          (telemetry metrics)
          (telemetry health))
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

    (define (text-response status reason body type)
      (make-http-response status reason
                          (list (cons "Content-Type" type))
                          body))

    (define (request-path req)
      (let* ((target (http-request-uri req))
             (n (string-length target)))
        (let loop ((i 0))
          (cond ((= i n) target)
                ((char=? (string-ref target i) #\?)
                 (substring target 0 i))
                (else (loop (+ i 1)))))))

    (define (make-handler cfg metrics health st)
      (let ((router (make-router)))
        (router-add! router "GET" "/"
          (lambda (req) (text-response 200 "OK" "npl-messages P0\n" "text/plain")))
        (router-add! router "GET" "/healthz"
          (lambda (req)
            (text-response 200 "OK"
                           (string-append "{\"status\":\""
                                          (if (health-ok? health) "ok" "degraded")
                                          "\"}\n")
                           "application/json")))
        (router-add! router "GET" "/readyz"
          (lambda (req)
            (if (and (db-health st) (= (store-version st) 4))
                (text-response 200 "OK" "ready\n" "text/plain")
                (text-response 503 "Service Unavailable" "not ready\n" "text/plain"))))
        (router-add! router "GET" "/metrics"
          (lambda (req)
            (text-response 200 "OK" (metrics->prometheus metrics)
                           "text/plain; version=0.0.4")))
        (let ((handler
                (lambda (req)
                  (metric-inc! metrics 'http_requests_total)
                  (call-with-values
                    (lambda ()
                      (router-match router (http-request-method req)
                                    (request-path req)))
                    (lambda (h params)
                      (if h
                          (h req)
                          (text-response 404 "Not Found" "Not Found\n" "text/plain")))))))
          (wrap-middleware handler (list (security-headers))))))

    (define (cmd-serve cfg)
      (with-storage cfg
        (lambda (st)
          (migrate! st)
          (let ((metrics (make-metrics))
                (health (make-health)))
            (metric-register! metrics 'http_requests_total 'counter "HTTP requests")
            (health-set! health 'db (db-health st) "")
            (say (string-append "listening on " (config-http-host cfg) ":"
                                (number->string (config-http-port cfg))))
            (http-serve (config-http-host cfg) (config-http-port cfg)
                        (make-handler cfg metrics health st))))))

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
          ((string=? (cli-command cli) "serve") (cmd-serve cfg))
          ((string=? (cli-command cli) "worker") (cmd-not-ready "worker" "P7"))
          ((string=? (cli-command cli) "admin") (cmd-not-ready "admin" "P1/P7"))
          (else
           (say (string-append "未知命令: " (cli-command cli)))
           #f))))))
