(define-library (connection c2s)
  ;; c2s 监听器与 I/O 泵（T-CONN-002）：每连接一个所有者虚拟线程，
  ;; io-pump 用 poll-set-wait! 同时等待 socket 可读 ∨ 出站队列非空（ADR-0003）。
  (export start-listener stop-listener connection-count)
  (import (scheme base)
          (scheme write)
          (npl net)
          (npl thread virtual)
          (connection transport)
          (connection wakeup)
          (xmpp xmlstream))
  (begin
    (define connections 0)

    (define (connection-count) connections)

    ;; 处理单个连接（所有者虚拟线程）
    (define (handle-connection sock)
      (let ((w (make-wakeup)))
        (wakeup-attach! w sock)
        (let ((parser (make-stream-parser)))
          (let loop ()
            ;; Io-pump：poll-set-wait! 等待 socket 可读或唤醒
            (let ((ready (wakeup-wait! w #f)))
              (if (not ready)
                  #f
                  (begin
                    ;; 读 socket
                    (let ((data (transport-read! (make-tcp-transport sock) 4096)))
                      (if (eof-object? data)
                          #f
                          (begin
                            (feed! parser data)
                            (let st-loop ()
                              (let ((s (next-stanza parser)))
                                (when s (st-loop))))
                            (loop)))))))))))

    (define listener-thread #f)
    (define listener-socket #f)

    (define (start-listener host port)
      (set! listener-socket (tcp-listen host port))
      (set! listener-thread
        (make-virtual-thread
          (lambda ()
            (let loop ()
              (let ((sock (tcp-accept listener-socket)))
                (set! connections (+ connections 1))
                (let ((t (make-virtual-thread (lambda () (handle-connection sock)))))
                  (virtual-thread-start! t))
                (loop))))))
      (virtual-thread-start! listener-thread)
      listener-socket)

    (define (stop-listener)
      (when listener-socket (tcp-close listener-socket))
      (set! listener-socket #f))))
