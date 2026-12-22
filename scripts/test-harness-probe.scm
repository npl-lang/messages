(import (scheme base)
        (scheme write)
        (npl fs)
        (harness))

;; TC-TEST-022 harness 起停、就绪轮询、清理
(let ((h (make-harness '((xmpp-port . 52224) (http-port . 18089)))))
  (harness-start! h)
  (unless (harness-wait-ready! h 40)
    (error "harness: server not ready"))
  (display "harness ready: /healthz 200")(newline)
  (harness-stop! h)
  (unless (not (fs-exists? (harness-dsn h))) (error "harness: dsn not cleaned"))
  (display "harness stopped: temp file cleaned")(newline))
