(define-library (messages lifecycle)
  ;; 组件 supervisor：按注册顺序启动、逆序停止，失败时回滚已启动组件。
  (export supervisor? make-supervisor supervisor-register!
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

    (define (supervisor-register! sup name start-thunk stop-thunk)
      (unless (and (procedure? start-thunk) (procedure? stop-thunk))
        (error "supervisor-register!: start/stop must be procedures" name))
      (%supervisor-components-set!
        sup
        (append (%supervisor-components sup)
                (list (list name start-thunk stop-thunk))))
      sup)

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
      (for-each
        (lambda (c) (guard (_ (else #f)) ((caddr c))))
        (reverse (%supervisor-components sup)))
      (%supervisor-state-set! sup 'stopped)
      sup)

    (define (supervisor-components sup) (%supervisor-components sup))))
