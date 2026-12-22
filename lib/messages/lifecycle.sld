(define-library (messages lifecycle)
  ;; 组件 supervisor：按注册顺序启动、逆序停止，失败时回滚已启动组件。
  ;; 带 drain-thunk 的组件（在途连接）在 stop! 时按「停 accept → 排空出站 → 断链」
  ;; 顺序回收（T-ROOT-005 / TC-ROOT-017）。
  (export supervisor? make-supervisor supervisor-register!
          supervisor-register-component!
          supervisor-start! supervisor-stop! supervisor-state
          supervisor-components)
  (import (scheme base) (scheme cxr))
  (begin
    (define-record-type <supervisor>
      (%make-supervisor components state)
      supervisor?
      (components %supervisor-components %supervisor-components-set!)
      (state %supervisor-state %supervisor-state-set!))

    (define (make-supervisor) (%make-supervisor '() 'stopped))

    (define (supervisor-register-component! sup name start-thunk stop-thunk drain-thunk)
      (unless (and (procedure? start-thunk) (procedure? stop-thunk))
        (error "supervisor-register!: start/stop must be procedures" name))
      (%supervisor-components-set!
        sup
        (append (%supervisor-components sup)
                (list (list name start-thunk stop-thunk drain-thunk))))
      sup)

    (define (supervisor-register! sup name start-thunk stop-thunk)
      (supervisor-register-component! sup name start-thunk stop-thunk #f))

    (define (supervisor-state sup) (%supervisor-state sup))

    (define (supervisor-start! sup)
      (let ((started '()))
        (guard (err
                 (else
                   (for-each
                     (lambda (c) (guard (_ (else #f)) ((caddr c))))
                     (reverse started))
                   (%supervisor-state-set! sup 'failed)
                   (raise err)))
          (for-each
            (lambda (c)
              ((cadr c))
              (set! started (cons c started)))
            (%supervisor-components sup)))
        (%supervisor-state-set! sup 'running)
        sup))

    (define (supervisor-stop! sup)
      (let ((cs (%supervisor-components sup)))
        ;; 1) 先停不带 drain 的组件（accept 监听器），逆序
        (for-each
          (lambda (c) (guard (_ (else #f)) ((caddr c))))
          (filter (lambda (c) (not (cadddr c))) (reverse cs)))
        ;; 2) 排空在途连接的出站队列，按注册序
        (for-each
          (lambda (c) (guard (_ (else #f)) ((cadddr c))))
          (filter (lambda (c) (cadddr c)) cs))
        ;; 3) 断链，按注册序
        (for-each
          (lambda (c) (guard (_ (else #f)) ((caddr c))))
          (filter (lambda (c) (cadddr c)) cs)))
      (%supervisor-state-set! sup 'stopped)
      sup)

    (define (filter pred xs)
      (let loop ((ys xs) (acc '()))
        (cond ((null? ys) (reverse acc))
              ((pred (car ys)) (loop (cdr ys) (cons (car ys) acc)))
              (else (loop (cdr ys) acc)))))

    (define (supervisor-components sup) (%supervisor-components sup))))
