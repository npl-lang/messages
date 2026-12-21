(define-library (connection transport)
  ;; 传输抽象（T-CONN-001，ADR-0003）：上层只依赖 transport-read!/write!/close!
  ;; 三个操作；明文 TCP 是 I1 实现，I2 的 TLS 与 I9 的 WS 复用同一接口替换。
  ;; 所有具体传输都以 <transport> 记录承载，恶意/关闭状态统一映射为
  ;; `transport-closed` 错误或 EOF，不让底层 socket 异常逃逸到上层。
  (export make-tcp-transport tcp-transport-connect
          tcp-transport-listen tcp-transport-accept tcp-transport-close-listener!
          transport? transport-closed? transport-peer-closed?
          transport-read! transport-write! transport-close!
          transport-closed-error?)
  (import (scheme base)
          (scheme case-lambda)
          (npl net))
  (begin

    (define-record-type <transport>
      (%make-transport sock closed? peer-closed?)
      transport?
      (sock transport-sock)
      (closed? transport-closed? transport-closed-set!)
      (peer-closed? transport-peer-closed? transport-peer-closed-set!))

    ;; 上层可据此把关闭分派为优雅停机或重连，不依赖具体传输实现。
    (define (transport-closed-error? obj)
      (and (error-object? obj)
           (string=? (error-object-message obj) "transport-closed")))

    (define (raise-transport-closed who)
      (error "transport-closed" who))

    ;; ---- 明文 TCP 构造 ---------------------------------------------------
    (define (make-tcp-transport sock)
      (%make-transport sock #f #f))

    (define (tcp-transport-connect host port)
      (make-tcp-transport (tcp-connect host port)))

    (define (tcp-transport-listen host port)
      (tcp-listen host port))

    (define (tcp-transport-accept listener)
      (make-tcp-transport (tcp-accept listener)))

    (define (tcp-transport-close-listener! listener)
      (tcp-close listener))

    ;; ---- 统一接口：read / write / close ----------------------------------
    ;; transport-read! : transport [count] -> bytevector | eof-object
    ;; 本地已关闭或底层读失败均返回 EOF（上层据此驱动 close-session）。
    (define transport-read!
      (case-lambda
        ((t) (transport-read! t 4096))
        ((t count)
         (unless (transport? t) (error "transport-read!: not a transport" t))
         (if (transport-closed? t)
             (eof-object)
             (guard (e (else
                        (transport-closed-set! t #t)
                        (eof-object)))
               (let ((r (socket-read (transport-sock t) count)))
                 (when (eof-object? r) (transport-peer-closed-set! t #t))
                 r))))))

    ;; transport-write! : transport bytevector -> count
    ;; 对端已关或底层写失败 → 抛 `transport-closed`，不崩溃。
    (define (transport-write! t bv)
      (unless (transport? t) (error "transport-write!: not a transport" t))
      (unless (bytevector? bv) (error "transport-write!: expected bytevector" bv))
      (when (or (transport-closed? t) (transport-peer-closed? t))
        (raise-transport-closed 'transport-write!))
      (guard (e (else (raise-transport-closed 'transport-write!)))
        (socket-write-all (transport-sock t) bv)))

    ;; transport-close! : transport -> unspecified（幂等）
    (define (transport-close! t)
      (unless (transport? t) (error "transport-close!: not a transport" t))
      (unless (transport-closed? t)
        (transport-closed-set! t #t)
        (guard (e (else #f))
          (socket-close (transport-sock t)))))

    )) ; end begin
