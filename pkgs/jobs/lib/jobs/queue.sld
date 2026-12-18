(define-library (jobs queue)
  ;; 持久化任务队列：入队、认领、完成、失败重试。
  ;; SQLite 走单写者串行；PostgreSQL 的 SKIP LOCKED 由 storage 方言层后续接入。
  (export enqueue! claim! ack! fail! backoff-ms job-count)
  (import (scheme base)
          (npl dbi)
          (npl uuid)
          (storage db)
          (storage dialect))
  (begin
    (define (enqueue! st queue kind payload . maybe-opts)
      (let* ((opts (if (null? maybe-opts) '() (car maybe-opts)))
             (now (now-ms))
             (max-attempts (alist-value opts 'max-attempts 5))
             (run-at (alist-value opts 'run-at now)))
        (dbi-exec (storage-conn st)
                  "INSERT INTO jobs (id,queue,kind,payload,state,attempts,max_attempts,run_at,created_at,updated_at) VALUES (?,?,?,?,?,?,?,?,?,?)"
                  (list (uuid->string (uuid-v7)) queue kind payload "pending"
                        0 max-attempts run-at now now))
        #t))

    (define (alist-value al k d)
      (let ((p (assq k al)))
        (if p (cdr p) d)))

    (define (claim! st worker queue)
      (let ((conn (storage-conn st))
            (now (now-ms)))
        (dbi-with-transaction
          conn
          (lambda (c)
            (let ((row (dbi-query-one
                         c
                         "SELECT id FROM jobs WHERE state = 'pending' AND run_at <= ? ORDER BY run_at LIMIT 1"
                         (list now))))
              (if (not row)
                  #f
                  (let ((id (vector-ref row 0)))
                    (dbi-exec c
                              "UPDATE jobs SET state = 'running', locked_by = ?, locked_until = ?, updated_at = ? WHERE id = ?"
                              (list worker (+ now 30000) now id))
                    id)))))))

    (define (ack! st id)
      (dbi-exec (storage-conn st)
                "UPDATE jobs SET state = 'done', locked_by = NULL, locked_until = NULL, updated_at = ? WHERE id = ?"
                (list (now-ms) id))
      #t)

    (define (backoff-ms attempts)
      (let loop ((n attempts) (ms 1000))
        (if (<= n 1)
            (min ms 3600000)
            (loop (- n 1) (min (* ms 2) 3600000)))))

    (define (fail! st id error-msg)
      (let ((conn (storage-conn st))
            (now (now-ms)))
        (dbi-with-transaction
          conn
          (lambda (c)
            (let* ((row (dbi-query-one c
                                       "SELECT attempts, max_attempts FROM jobs WHERE id = ?"
                                       (list id)))
                   (attempts (+ (vector-ref row 0) 1))
                   (max-attempts (vector-ref row 1)))
              (if (>= attempts max-attempts)
                  (dbi-exec c
                            "UPDATE jobs SET state = 'dead', attempts = ?, last_error = ?, updated_at = ? WHERE id = ?"
                            (list attempts error-msg now id))
                  (dbi-exec c
                            "UPDATE jobs SET state = 'pending', attempts = ?, last_error = ?, locked_by = NULL, locked_until = NULL, run_at = ?, updated_at = ? WHERE id = ?"
                            (list attempts error-msg (+ now (backoff-ms attempts)) now id)))
              #t)))))

    (define (job-count st state)
      (let ((row (dbi-query-one (storage-conn st)
                                "SELECT COUNT(*) FROM jobs WHERE state = ?"
                                (list state))))
        (vector-ref row 0)))))
