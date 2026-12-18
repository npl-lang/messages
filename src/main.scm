(import (scheme base)
        (scheme write)
        (scheme process-context)
        (messages cli)
        (messages app))

(define args (cdr (command-line)))
(define opts (parse-cli args))

(cond
  ((cli-help? opts)
   (display (cli-usage)))
  ((cli-version? opts)
   (display "npl-messages 0.1.1\n"))
  (else
   (exit (if (run-app opts) 0 1))))
