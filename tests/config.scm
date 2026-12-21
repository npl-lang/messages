(import (scheme base)
        (scheme file)
        (npl test)
        (npl fs)
        (npl process)
        (messages config))

(test-begin "messages-config")

;; ---------------------------------------------------------------------------
;; TC-ROOT-001 十个字段默认值
;; ---------------------------------------------------------------------------
(let ((c (default-config)))
  (test-equal "TC-ROOT-001 domain" "localhost" (config-domain c))
  (test-equal "TC-ROOT-001 data-dir" "./data" (config-data-dir c))
  (test-equal "TC-ROOT-001 driver" 'sqlite3 (config-driver c))
  (test-equal "TC-ROOT-001 dsn" "./data/messages.db" (config-dsn c))
  (test-equal "TC-ROOT-001 log-level" "info" (config-log-level c))
  (test-equal "TC-ROOT-001 xmpp-port" 5222 (config-xmpp-port c))
  (test-equal "TC-ROOT-001 xmpp-host" "127.0.0.1" (config-xmpp-host c))
  (test-equal "TC-ROOT-001 allow-plaintext" #f (config-allow-plaintext c))
  (test-equal "TC-ROOT-001 http-host" "127.0.0.1" (config-http-host c))
  (test-equal "TC-ROOT-001 http-port" 8080 (config-http-port c))
  (test-equal "TC-ROOT-001 alist 10 项" 10 (length (config->alist c))))

;; ---------------------------------------------------------------------------
;; TC-ROOT-002 嵌套 db/xmpp 解析，未给字段取默认
;; ---------------------------------------------------------------------------
(let ((c (config-from-alist
           '((domain "example.org")
             (data-dir "/srv/messages")
             (db (driver sqlite3) (dsn "/srv/messages/m.db"))
             (xmpp (port 5223))))))
  (test-equal "TC-ROOT-002 domain" "example.org" (config-domain c))
  (test-equal "TC-ROOT-002 dsn" "/srv/messages/m.db" (config-dsn c))
  (test-equal "TC-ROOT-002 xmpp-port" 5223 (config-xmpp-port c))
  (test-equal "TC-ROOT-002 driver" 'sqlite3 (config-driver c))
  (test-equal "TC-ROOT-002 xmpp-host default" "127.0.0.1" (config-xmpp-host c))
  (test-equal "TC-ROOT-002 allow-plaintext default" #f (config-allow-plaintext c)))

;; ---------------------------------------------------------------------------
;; TC-ROOT-003 嵌套 http vs 扁平键
;; ---------------------------------------------------------------------------
(let ((c (config-from-alist
           '((http (host "0.0.0.0") (port 9090))))))
  (test-equal "TC-ROOT-003 nested http-host" "0.0.0.0" (config-http-host c))
  (test-equal "TC-ROOT-003 nested http-port" 9090 (config-http-port c))
  (test-equal "TC-ROOT-003 alist 10 项" 10 (length (config->alist c))))
(let ((c (config-from-alist '((http-port 8081)))))
  (test-equal "TC-ROOT-003 flat http-host default" "127.0.0.1" (config-http-host c))
  (test-equal "TC-ROOT-003 flat http-port" 8081 (config-http-port c)))

;; ---------------------------------------------------------------------------
;; TC-ROOT-004 环境变量覆盖
;; ---------------------------------------------------------------------------
(define (setenv/var k v) (set-environment-variable! k v))
(define (unsetenv/var k) (delete-environment-variable! k))
(let ((vars '("MESSAGES_DOMAIN" "MESSAGES_XMPP_PORT" "MESSAGES_HTTP_PORT"
              "MESSAGES_DB_DSN" "MESSAGES_LOG_LEVEL"
              "MESSAGES_XMPP_HOST" "MESSAGES_ALLOW_PLAINTEXT")))
  (for-each unsetenv/var vars)
  (setenv/var "MESSAGES_DOMAIN" "example.net")
  (setenv/var "MESSAGES_XMPP_PORT" "52220")
  (setenv/var "MESSAGES_HTTP_PORT" "8088")
  (setenv/var "MESSAGES_DB_DSN" ":memory:")
  (setenv/var "MESSAGES_LOG_LEVEL" "debug")
  (let ((c (load-config #f)))
    (test-equal "TC-ROOT-004 domain" "example.net" (config-domain c))
    (test-equal "TC-ROOT-004 xmpp-port" 52220 (config-xmpp-port c))
    (test-equal "TC-ROOT-004 http-port" 8088 (config-http-port c))
    (test-equal "TC-ROOT-004 dsn" ":memory:" (config-dsn c))
    (test-equal "TC-ROOT-004 log-level" "debug" (config-log-level c))
    (test-equal "TC-ROOT-004 valid" #t (config-valid? c)))
  (unsetenv/var "MESSAGES_DOMAIN")
  (unsetenv/var "MESSAGES_XMPP_PORT")
  (unsetenv/var "MESSAGES_HTTP_PORT")
  (unsetenv/var "MESSAGES_DB_DSN")
  (unsetenv/var "MESSAGES_LOG_LEVEL"))

;; 新增环境变量：xmpp-host / allow-plaintext
(let ((vars '("MESSAGES_XMPP_HOST" "MESSAGES_ALLOW_PLAINTEXT")))
  (for-each unsetenv/var vars)
  (setenv/var "MESSAGES_XMPP_HOST" "localhost")
  (setenv/var "MESSAGES_ALLOW_PLAINTEXT" "1")
  (let ((c (load-config #f)))
    (test-equal "TC-ROOT-004 xmpp-host env" "localhost" (config-xmpp-host c))
    (test-equal "TC-ROOT-004 allow-plaintext env" #t (config-allow-plaintext c))
    (test-equal "TC-ROOT-004 loopback plaintext valid" #t (config-valid? c)))
  (setenv/var "MESSAGES_XMPP_HOST" "0.0.0.0")
  (let ((c (load-config #f)))
    (test-equal "TC-ROOT-004 non-loopback plaintext invalid" #f (config-valid? c)))
  (for-each unsetenv/var vars))

;; ---------------------------------------------------------------------------
;; TC-ROOT-005 config-valid? 非法值精确返回 #f
;; ---------------------------------------------------------------------------
(test-equal "TC-ROOT-005 empty domain" #f (config-valid?
  (config-from-alist '((domain "")))))
(test-equal "TC-ROOT-005 bad driver" #f (config-valid?
  (config-from-alist '((db (driver mysql))))))
(test-equal "TC-ROOT-005 port 0" #f (config-valid?
  (config-from-alist '((xmpp (port 0))))))
(test-equal "TC-ROOT-005 port 65536" #f (config-valid?
  (config-from-alist '((http (port 65536))))))
(test-equal "TC-ROOT-005 port 1" #t (config-valid?
  (config-from-alist '((xmpp (port 1))))))
(test-equal "TC-ROOT-005 port 65535" #t (config-valid?
  (config-from-alist '((http (port 65535))))))
(test-equal "TC-ROOT-005 plaintext non-loopback" #f (config-valid?
  (config-from-alist '((xmpp (host "0.0.0.0") (allow-plaintext #t))))))
(test-equal "TC-ROOT-005 plaintext loopback" #t (config-valid?
  (config-from-alist '((xmpp (host "127.0.0.1") (allow-plaintext #t))))))

;; ---------------------------------------------------------------------------
;; TC-ROOT-006 load-config 文件存在 / 不存在 / 自定义路径
;; ---------------------------------------------------------------------------
(for-each unsetenv/var '("MESSAGES_DOMAIN"))
(test-equal "TC-ROOT-006 no file" "localhost" (config-domain (load-config #f)))
(test-equal "TC-ROOT-006 nonexistent path" "localhost"
            (config-domain (load-config "/不存在的路径/config.scm")))
(let* ((tmp (get-environment-variable "TMPDIR"))
       (path (string-append (if tmp tmp "/tmp") "/messages-config-test.scm")))
  (write-file-string path "((domain \"d.example\"))")
  (let ((c (load-config path)))
    (test-equal "TC-ROOT-006 custom file" "d.example" (config-domain c))
    (test-equal "TC-ROOT-006 custom file valid" #t (config-valid? c)))
  (delete-file path))

(test-end "messages-config")
