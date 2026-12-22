(define-library (messages config)
  ;; 配置读取与校验：S 表达式文件 + 环境变量覆盖。
  ;; 文件形如：((domain "example.org") (data-dir "./data")
  ;;           (db (driver sqlite3) (dsn "./data/messages.db"))
  ;;           (xmpp (port 5222) (host "127.0.0.1") (allow-plaintext #f))
  ;;           (log-level "info"))
  (export config? config-domain config-data-dir config-driver config-dsn
          config-log-level config-xmpp-port config-xmpp-host config-allow-plaintext
          config-http-host config-http-port
          config-tls-cert-file config-tls-key-file config-tls-min-version config-tls-ca-file
          config-ref config->alist default-config load-config config-valid?
          config-from-alist)
  (import (scheme base)
          (scheme file)
          (scheme read)
          (scheme process-context)
          (npl fs))
  (begin
    (define-record-type <config>
      (%make-config data tls)
      config?
      (data %config-data)
      (tls %config-tls))

    ;; TLS 选项独立于核心 alist（config->alist 保持 I1 的 10 项契约）。
    (define (tls-defaults)
      (list (cons 'cert-file #f)
            (cons 'key-file #f)
            (cons 'min-version "1.2")
            (cons 'ca-file #f)))

    (define (default-config)
      (%make-config
        (list (cons 'domain "localhost")
              (cons 'data-dir "./data")
              (cons 'db-driver 'sqlite3)
              (cons 'db-dsn "./data/messages.db")
              (cons 'log-level "info")
              (cons 'xmpp-port 5222)
              (cons 'xmpp-host "127.0.0.1")
              (cons 'allow-plaintext #f)
              (cons 'http-host "127.0.0.1")
              (cons 'http-port 8080))
        (tls-defaults)))

    (define (alist-value al k d)
      (let ((p (assq k al)))
        (if p (cdr p) d)))

    ;; 配置文件里的条目形如 (domain "x")，cdr 是单元素列表；
    ;; 内部 alist 则是点对 (domain . "x")。统一取“值”。
    (define (entry-value al k d)
      (let ((p (assq k al)))
        (cond ((not p) d)
              ((pair? (cdr p)) (if (null? (cdr p)) d (car (cdr p))))
              (else (cdr p)))))

    (define (config-ref cfg key . maybe-default)
      (let ((d (if (null? maybe-default) #f (car maybe-default))))
        (alist-value (%config-data cfg) key d)))

    (define (config-domain cfg)    (config-ref cfg 'domain))
    (define (config-data-dir cfg)  (config-ref cfg 'data-dir))
    (define (config-driver cfg)    (config-ref cfg 'db-driver))
    (define (config-dsn cfg)       (config-ref cfg 'db-dsn))
    (define (config-log-level cfg) (config-ref cfg 'log-level))
    (define (config-xmpp-port cfg) (config-ref cfg 'xmpp-port))
    (define (config-xmpp-host cfg) (config-ref cfg 'xmpp-host))
    (define (config-allow-plaintext cfg) (config-ref cfg 'allow-plaintext))
    (define (config-http-host cfg) (config-ref cfg 'http-host))
    (define (config-http-port cfg) (config-ref cfg 'http-port))
    (define (config->alist cfg)    (%config-data cfg))
    (define (tls-ref cfg key) (alist-value (%config-tls cfg) key #f))
    (define (config-tls-cert-file cfg) (tls-ref cfg 'cert-file))
    (define (config-tls-key-file cfg)  (tls-ref cfg 'key-file))
    (define (config-tls-min-version cfg) (tls-ref cfg 'min-version))
    (define (config-tls-ca-file cfg) (tls-ref cfg 'ca-file))

    (define (config-from-alist al)
      (let* ((db (alist-value al 'db '()))
             (xmpp (alist-value al 'xmpp '()))
             (http (alist-value al 'http '())))
        (%make-config
          (list (cons 'domain    (entry-value al 'domain "localhost"))
                (cons 'data-dir  (entry-value al 'data-dir "./data"))
                (cons 'db-driver (entry-value db 'driver
                                   (entry-value al 'db-driver 'sqlite3)))
                (cons 'db-dsn    (entry-value db 'dsn
                                   (entry-value al 'db-dsn "./data/messages.db")))
                (cons 'log-level (entry-value al 'log-level "info"))
                (cons 'xmpp-port (entry-value xmpp 'port
                                   (entry-value al 'xmpp-port 5222)))
                (cons 'xmpp-host (entry-value xmpp 'host
                                   (entry-value al 'xmpp-host "127.0.0.1")))
                (cons 'allow-plaintext (entry-value xmpp 'allow-plaintext
                                          (entry-value al 'allow-plaintext #f)))
                (cons 'http-host (entry-value http 'host
                                   (entry-value al 'http-host "127.0.0.1")))
                (cons 'http-port (entry-value http 'port
                                   (entry-value al 'http-port 8080))))
          (let ((tls (alist-value al 'tls '())))
            (list (cons 'cert-file (entry-value tls 'cert-file
                                     (entry-value al 'tls-cert-file #f)))
                  (cons 'key-file (entry-value tls 'key-file
                                    (entry-value al 'tls-key-file #f)))
                  (cons 'min-version (entry-value tls 'min-version
                                       (entry-value al 'tls-min-version "1.2")))
                  (cons 'ca-file (entry-value tls 'ca-file
                                   (entry-value al 'tls-ca-file #f))))))))

    (define (env-over! data key var conv)
      (let ((v (get-environment-variable var)))
        (when v
          (let ((p (assq key data)))
            (when p (set-cdr! p (conv v)))))))

    (define (env->bool v)
      (or (string=? v "1")
          (string=? v "true")
          (string=? v "#t")
          (string=? v "yes")))

    (define (env-apply! cfg)
      (let ((data (%config-data cfg))
            (tls (%config-tls cfg)))
        (env-over! data 'domain    "MESSAGES_DOMAIN"    (lambda (v) v))
        (env-over! data 'data-dir  "MESSAGES_DATA_DIR"  (lambda (v) v))
        (env-over! data 'db-driver "MESSAGES_DB_DRIVER" string->symbol)
        (env-over! data 'db-dsn    "MESSAGES_DB_DSN"    (lambda (v) v))
        (env-over! data 'log-level "MESSAGES_LOG_LEVEL" (lambda (v) v))
        (env-over! data 'xmpp-port "MESSAGES_XMPP_PORT" string->number)
        (env-over! data 'xmpp-host "MESSAGES_XMPP_HOST" (lambda (v) v))
        (env-over! data 'allow-plaintext "MESSAGES_ALLOW_PLAINTEXT" env->bool)
        (env-over! data 'http-host "MESSAGES_HTTP_HOST" (lambda (v) v))
        (env-over! data 'http-port "MESSAGES_HTTP_PORT" string->number)
        (env-over! tls 'cert-file "MESSAGES_TLS_CERT_FILE" (lambda (v) v))
        (env-over! tls 'key-file  "MESSAGES_TLS_KEY_FILE"  (lambda (v) v))
        (env-over! tls 'min-version "MESSAGES_TLS_MIN_VERSION" (lambda (v) v))
        (env-over! tls 'ca-file "MESSAGES_TLS_CA_FILE" (lambda (v) v))
        cfg))

    (define (load-config path)
      (env-apply!
        (if (and path (fs-file? path))
            (call-with-input-file path
              (lambda (p) (config-from-alist (read p))))
            (default-config))))

    ;; 回环地址：localhost、::1、127.0.0.0/8。
    (define (loopback-host? h)
      (and (string? h)
           (or (string=? h "localhost")
               (string=? h "::1")
               (let* ((s "127.") (len (string-length s)))
                 (and (>= (string-length h) len)
                      (let loop ((i 0))
                        (cond ((= i len) #t)
                              ((char=? (string-ref h i) (string-ref s i))
                               (loop (+ i 1)))
                              (else #f))))))))

    (define (config-valid? cfg)
      (and (string? (config-domain cfg))
           (> (string-length (config-domain cfg)) 0)
           (memq (config-driver cfg) '(sqlite3 postgresql))
           (integer? (config-xmpp-port cfg))
           (>= (config-xmpp-port cfg) 1)
           (<= (config-xmpp-port cfg) 65535)
           (integer? (config-http-port cfg))
           (>= (config-http-port cfg) 1)
           (<= (config-http-port cfg) 65535)
           ;; I1 明文偏离：allow-plaintext 仅允许绑定回环地址（EXECUTION-PLAN §5.7）。
           (or (not (config-allow-plaintext cfg))
               (loopback-host? (config-xmpp-host cfg)))))))
