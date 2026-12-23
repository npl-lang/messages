(define-library (messages app)
  ;; 组装层命令分发：doctor / migrate / serve 已实装。
  (export run-app)
  (import (scheme base)
          (scheme write)
          (scheme process-context)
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
          (messages lifecycle)
          (npl net)
          (npl thread virtual)
          (storage db)
          (storage migrations)
          (storage accounts)
          (npl dbi)
          (auth account)
          (auth scram-store)
          (web router)
          (web middleware)
          (telemetry metrics)
          (telemetry health)
          (connection c2s)
          (connection tls-io))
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
            (if (and (db-health st) = (store-version st) (length (migration-list)))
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

    ;; 控制端口：默认 http-port + 1，可用 MESSAGES_CONTROL_PORT 覆盖（仅 loopback）。
    (define (control-port cfg)
      (let ((v (get-environment-variable "MESSAGES_CONTROL_PORT")))
        (if v (string->number v) (+ (config-http-port cfg) 1))))

    ;; messages shutdown：向控制端口发一条指令，让 serve 走 supervisor 优雅停机。
    (define (cmd-shutdown cfg)
      (let ((port (control-port cfg)))
        (guard (e (else
                    (say (string-append "shutdown: 无法连接控制端口 "
                                       (number->string port)))
                    #f))
          (let ((s (tcp-connect "127.0.0.1" port)))
            (socket-write-all s (string->utf8 "shutdown\n"))
            (let ((r (guard (e (else "")) (socket-read-line s))))
              (socket-close s)
              (say (string-append "shutdown: " (if (string? r) r "")))
              #t)))))

    (define (cmd-serve cfg)
      (with-storage cfg
        (lambda (st)
          (migrate! st)
          (let ((metrics (make-metrics))
                (health (make-health))
                (sup (make-supervisor))
                (http-srv #f))
            (metric-register! metrics 'http_requests_total 'counter "HTTP requests")
            (metric-register! metrics 'xmpp_connections 'gauge "XMPP connections")
            (metric-register! metrics 'xmpp_stanzas_total 'counter "XMPP stanzas")
            (health-set! health 'db (db-health st) "")
            ;; T-ROOT-003 hooks 接线：只经 hook 总线分派，不 import 兄弟服务。
            (let ((hooks (make-hooks)))
              (hook-register! hooks 'sync 'connection-stanza
                (lambda (from stanza)
                  (metric-inc! metrics 'xmpp_stanzas_total)
                  #t))
              (hook-register! hooks 'sync 'session-closed
                (lambda (jid) #t))
              (let* ((pol (tls-policy (config-tls-cert-file cfg)
                                      (config-tls-key-file cfg)))
                     (tls-cfg (if (and pol (tls-policy-available? pol))
                                  (tls-policy-config pol)
                                  #f))
                     (ctx (make-c2s-context
                           (config-domain cfg)
                           (lambda (user password)
                             (verify-password st (config-domain cfg) user password))
                           metrics #f #f
                           (lambda (event . args)
                             (apply hook-emit! hooks 'sync event args))
                           tls-cfg
                           st
                           (list (cons 'tls (if tls-cfg #t #f))
                                 (cons 'tls-cert-file (config-tls-cert-file cfg))
                                 (cons 'xmpp-host (config-xmpp-host cfg))
                                 (cons 'channel-binding #f)
                                 (cons 'allow-plaintext
                                       (or (config-allow-plaintext cfg)
                                           (not tls-cfg)))
                                 (cons 'scram-verifier
                                       (lambda (mech domain user)
                                         (scram-verifier-load st domain user mech)))
                                 (cons 'scram-generate
                                       (lambda (mech domain user pass)
                                         (scram-verifier-store st domain user pass mech)))))))
                ;; 组件化启动/停止：c2s 带占位 drain（真正排空在途 stanza 留 T-ROOT-014）
                (supervisor-register-component! sup "c2s"
                  (lambda () (start-listener ctx (config-xmpp-host cfg)
                                            (config-xmpp-port cfg)))
                  (lambda () (stop-listener))
                  (lambda () #t))
                (supervisor-register! sup "http"
                  (lambda () (set! http-srv
                               (http-server-start (config-http-host cfg)
                                                  (config-http-port cfg)
                                                  (make-handler cfg metrics health st))))
                  (lambda () (when http-srv (http-server-stop http-srv))))
                (supervisor-start! sup)
                (say (string-append "listening on " (config-http-host cfg) ":"
                                    (number->string (config-http-port cfg))))
                ;; 控制监听器：收到任意一行指令 → supervisor-stop! → 关闭控制端口 → 退出
                (let* ((cport (control-port cfg))
                       (ctl (tcp-listen "127.0.0.1" cport))
                       (ctl-vt (make-virtual-thread
                                 (lambda ()
                                   (let ((s (tcp-accept ctl)))
                                     (guard (e (else #f)) (socket-read-line s))
                                     (guard (e (else #f))
                                       (socket-write-all s (string->utf8 "ok\n")))
                                     (guard (e (else #f)) (socket-close s))
                                     (supervisor-stop! sup)
                                     (tcp-close ctl))))))
                  (virtual-thread-start! ctl-vt)
                  (virtual-thread-join! ctl-vt))))))))

    ;; cmd-admin : 管理子命令 add-user / disable-user / change-password。
    ;; rest = (子命令 用户名 参数...)，--password 的值从 rest 中解析。
    (define (cmd-admin cfg rest)
      (define (opt-value key xs)
        (let loop ((ys xs))
          (cond ((null? ys) #f)
                ((string=? (car ys) key) (if (null? (cdr ys)) #f (cadr ys)))
                (else (loop (cdr ys))))))
      (if (null? rest)
          (begin (say "admin: 缺少子命令") #f)
          (let ((sub (car rest)) (args (cdr rest)))
            (cond
              ((string=? sub "add-user")
               (if (or (null? args) (not (opt-value "--password" args)))
                   (begin (say "admin add-user: 需要用户名与 --password") #f)
                   (with-storage cfg
                     (lambda (st)
                       (migrate! st)
                       (guard (e ((dbi-error? e)
                                  (say (string-append "用户已存在: " (car args)))
                                  #f))
                         (let ((pass (opt-value "--password" args)))
                           (create-account st (config-domain cfg) (car args) pass)
                           (scram-verifier-store st (config-domain cfg) (car args)
                                                 pass "SCRAM-SHA-256")
                           (scram-verifier-store st (config-domain cfg) (car args)
                                                 pass "SCRAM-SHA-1"))
                         (say (string-append "已创建用户: " (car args)))
                         #t)))))
              ((string=? sub "disable-user")
               (if (null? args)
                   (begin (say "admin disable-user: 需要用户名") #f)
                   (with-storage cfg
                     (lambda (st)
                       (migrate! st)
                       (guard (e (else
                                  (say (string-append "禁用失败: " (car args)))
                                  #f))
                         (account-disable! st (config-domain cfg) (car args))
                         (say (string-append "已禁用: " (car args)))
                         #t)))))
              (else
               (say (string-append "admin: 未知子命令 " sub))
               #f)))))

    (define (cmd-not-ready cmd phase)
      (say (string-append "命令 " cmd " 将在 " phase " 阶段实现。"))
      #t)

    (define (run-app cli)
      (let ((cfg (load-config (cli-config-path cli))))
        (cond
          ((not (config-valid? cfg))
           (say "配置无效：请检查 domain / driver / 端口。")
           #f)
          ((string=? (cli-command cli) "shutdown") (cmd-shutdown cfg))
          ((string=? (cli-command cli) "doctor") (cmd-doctor cfg))
          ((string=? (cli-command cli) "migrate") (cmd-migrate cfg))
          ((string=? (cli-command cli) "serve") (cmd-serve cfg))
          ((string=? (cli-command cli) "worker") (cmd-not-ready "worker" "P7"))
          ((string=? (cli-command cli) "admin") (cmd-admin cfg (cli-rest cli)))
          (else
           (say (string-append "未知命令: " (cli-command cli)))
           #f))))))
