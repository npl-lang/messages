
(import (scheme base) (npl test) (messages config) (messages context)
        (messages hooks) (messages lifecycle) (messages bridge) (storage db))

(test-begin "messages-smoke")
;; TC-ROOT-007/016 context 字段与注册器往返
(let* ((cfg (default-config))
       (ctx (make-context cfg (make-hooks)))
       (reg 'fake-registry))
  (test-equal "TC-ROOT-007 domain" "localhost" (context-domain ctx))
  (test-assert "TC-ROOT-007 now>0" (> (context-now ctx) 0))
  (test-equal "TC-ROOT-007 bridge rules" 'follow-remote-same-software
              (caar bridge-rules))
  (test-equal "TC-ROOT-007 config identity" #t (eq? cfg (context-config ctx)))
  (test-equal "TC-ROOT-016 registry roundtrip" reg
              (context-registry (context-set-registry! ctx reg)))
  (test-equal "TC-ROOT-016 storage roundtrip" 'fake-storage
              (context-storage (context-set-storage! ctx 'fake-storage))))
(let* ((cfg (default-config))
       (h (make-hooks))
       (ctx (make-context cfg h))
       (sup (make-supervisor)))
  (test-equal "context domain" "localhost" (context-domain ctx))
  (test-assert "context clock" (> (context-now ctx) 0))
  (test-equal "bridge rules present" 'follow-remote-same-software
              (caar bridge-rules))
  (let ((started '()))
    (supervisor-register! sup "a"
                          (lambda () (set! started (cons 'a started)))
                          (lambda () (set! started (cons 'stop-a started))))
    (supervisor-register! sup "b"
                          (lambda () (set! started (cons 'b started)))
                          (lambda () (set! started (cons 'stop-b started))))
    (supervisor-start! sup)
    (test-equal "supervisor running" 'running (supervisor-state sup))
    (test-equal "start order" '(b a) started)
    (supervisor-stop! sup)
    (test-equal "supervisor stopped" 'stopped (supervisor-state sup))
    (test-equal "stop order" '(stop-a stop-b b a) started)))
;; TC-ROOT-017 优雅停机：先停 accept → 排空 → 断链
(let* ((sup (make-supervisor))
       (log '()))
  (supervisor-register-component! sup "c1"
    (lambda () #f) (lambda () (set! log (cons 'close-c1 log)))
    (lambda () (set! log (cons 'drain-c1 log))))
  (supervisor-register-component! sup "c2"
    (lambda () #f) (lambda () (set! log (cons 'close-c2 log)))
    (lambda () (set! log (cons 'drain-c2 log))))
  (supervisor-register! sup "accept"
    (lambda () #f) (lambda () (set! log (cons 'stop-accept log))))
  (supervisor-start! sup)
  (supervisor-stop! sup)
  (test-equal "TC-ROOT-017 stop order" '(stop-accept drain-c1 drain-c2 close-c1 close-c2)
              (reverse log))
  (test-equal "TC-ROOT-017 stopped" 'stopped (supervisor-state sup)))
(test-end "messages-smoke")
