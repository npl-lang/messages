(define-library (harness)
  ;; E2E harness（T-TEST-003）：起停 messages serve 进程、临时端口/DSN、
  ;; 40×0.5s 就绪轮询、清理与 transcript 记录。
  (export make-harness harness-start! harness-wait-ready! harness-stop!
          harness-ready? harness-dsn harness-xmpp-port harness-http-port
          harness-pid make-transcript transcript-record! transcript->string)
  (import (scheme base)
          (scheme write)
          (npl fs)
          (npl process)
          (npl uuid)
          (npl string))
  (begin
    (define-record-type <harness>
      (%make-harness dsn xmpp-port http-port log pid transcript) harness?
      (dsn harness-dsn)
      (xmpp-port harness-xmpp-port)
      (http-port harness-http-port)
      (log harness-log)
      (pid harness-pid harness-pid-set!)
      (transcript harness-transcript))

    (define (make-harness . maybe-opts)
      (let* ((opts (if (null? maybe-opts) '() (car maybe-opts)))
             (tag (uuid->string (uuid-v4)))
             (tmp (let ((p (assq 'tmp opts))) (if p (cdr p) "/tmp")))
             (xp (let ((p (assq 'xmpp-port opts))) (if p (cdr p) 52220)))
             (hp (let ((p (assq 'http-port opts))) (if p (cdr p) 18080))))
        (%make-harness (string-append tmp "/messages-e2e-" tag ".db")
                       xp hp
                       (string-append tmp "/messages-e2e-" tag ".log")
                       #f
                       '())))

    (define (sh cmd)
      (run-process (list "sh" "-c" cmd) #f))

    (define (harness-start! h)
      ;; 管理员建号（真实独立进程，临时文件 DSN 跨进程共享）
      (sh (string-append "MESSAGES_DB_DSN=" (harness-dsn h)
                         " npl run messages admin add-user alice --password s3cret >/dev/null 2>&1"))
      (sh (string-append "MESSAGES_DB_DSN=" (harness-dsn h)
                         " npl run messages admin add-user bob --password hunter2 >/dev/null 2>&1"))
      ;; 起后台 serve，记录 PID
      (let ((pidfile (string-append (harness-dsn h) ".pid")))
        (sh (string-append
              "MESSAGES_DOMAIN=localhost MESSAGES_XMPP_HOST=127.0.0.1 "
              "MESSAGES_XMPP_PORT=" (number->string (harness-xmpp-port h)) " "
              "MESSAGES_HTTP_PORT=" (number->string (harness-http-port h)) " "
              "MESSAGES_ALLOW_PLAINTEXT=1 MESSAGES_DB_DSN=" (harness-dsn h) " "
              "npl run messages serve > " (harness-log h) " 2>&1 & echo $! > " pidfile))
        (harness-pid-set! h (string->number (read-file-string pidfile))))
      h)

    (define (harness-ready? h)
      (= 0 (sh (string-append "curl -sf http://127.0.0.1:"
                              (number->string (harness-http-port h))
                              "/healthz >/dev/null 2>&1"))))

    (define (harness-wait-ready! h . maybe-max)
      (let ((max (if (null? maybe-max) 40 (car maybe-max))))
        (let loop ((i 0))
          (cond ((harness-ready? h) #t)
                ((>= i max) #f)
                (else (sh "sleep 0.5") (loop (+ i 1)))))))

    (define (harness-stop! h)
      (let ((pid (harness-pid h))
            (xp (number->string (harness-xmpp-port h)))
            (hp (number->string (harness-http-port h))))
        (when pid
          ;; npl run 会派生 npl-driver 子进程，先按父子关系清理
          (sh (string-append "pkill -P " (number->string pid) " 2>/dev/null || true"))
          (sh (string-append "kill " (number->string pid) " 2>/dev/null || true"))
          (harness-pid-set! h #f))
        ;; 子进程可能被 reparent 到 PID 1，按端口兜底清理，避免遗留占端口
        (sh (string-append "for p in $(lsof -t -nP -iTCP:" xp
                           " -sTCP:LISTEN 2>/dev/null); do kill $p 2>/dev/null || true; done"))
        (sh (string-append "for p in $(lsof -t -nP -iTCP:" hp
                           " -sTCP:LISTEN 2>/dev/null); do kill $p 2>/dev/null || true; done"))
        (when (fs-exists? (harness-dsn h)) (fs-delete-file (harness-dsn h)))
        (when (fs-exists? (harness-log h)) (fs-delete-file (harness-log h)))
        (when (fs-exists? (string-append (harness-dsn h) ".pid"))
          (fs-delete-file (string-append (harness-dsn h) ".pid")))
        h))

    (define (make-transcript) '())
    (define (transcript-record! t line) (cons line t))
    (define (transcript->string lines)
      (apply string-append (map (lambda (s) (string-append s "\n")) (reverse lines))))))
