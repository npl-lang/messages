(define-library (messages hooks)
  ;; 进程内事件总线：同步 hook 与 after-commit hook 两类。
  (export hooks? make-hooks hook-register! hook-emit! hook-count hook-clear!)
  (import (scheme base))
  (begin
    (define-record-type <hooks>
      (%make-hooks sync after)
      hooks?
      (sync %hooks-sync %hooks-sync-set!)
      (after %hooks-after %hooks-after-set!))

    (define (make-hooks) (%make-hooks '() '()))

    (define (phase-table hooks phase)
      (cond ((eq? phase 'sync) (%hooks-sync hooks))
            ((eq? phase 'after-commit) (%hooks-after hooks))
            (else (error "hook phase must be 'sync or 'after-commit" phase))))

    (define (hook-register! hooks phase event proc)
      (unless (procedure? proc)
        (error "hook-register!: expected procedure" proc))
      (let* ((table (phase-table hooks phase))
             (found? (and (assq event table) #t))
             (new-table
               (if found?
                   (map (lambda (entry)
                          (if (eq? (car entry) event)
                              (cons event (append (cdr entry) (list proc)))
                              entry))
                        table)
                   (cons (cons event (list proc)) table))))
        (if (eq? phase 'sync)
            (%hooks-sync-set! hooks new-table)
            (%hooks-after-set! hooks new-table))
        hooks))

    (define (hook-emit! hooks phase event . args)
      (let ((p (assq event (phase-table hooks phase))))
        (if p
            (map (lambda (f) (apply f args)) (cdr p))
            '())))

    (define (hook-count hooks phase event)
      (let ((p (assq event (phase-table hooks phase))))
        (if p (length (cdr p)) 0)))

    (define (hook-clear! hooks)
      (%hooks-sync-set! hooks '())
      (%hooks-after-set! hooks '())
      hooks)))
