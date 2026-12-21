(import (scheme base)
        (scheme cxr)
        (npl test)
        (npl net)
        (connection transport))

(test-begin "connection-transport")

(define (pair)
  ;; 建立一对已连接的明文 TCP 传输：listener 用端口 0 取临时端口。
  (let* ((listener (tcp-transport-listen "127.0.0.1" 0))
         (port (tcp-local-port listener))
         (client (tcp-transport-connect "127.0.0.1" port))
         (server (tcp-transport-accept listener)))
    (tcp-transport-close-listener! listener)
    (values client server)))

;; ---------------------------------------------------------------------------
;; TC-CONN-001 写入字节可被对端逐字节读回，close 后读返回 EOF
;; ---------------------------------------------------------------------------
(let-values (((client server) (pair)))
  (let ((payload (string->utf8 "hello transport\n")))
    (transport-write! client payload)
    (let ((got (transport-read! server (bytevector-length payload))))
      (test-equal "TC-CONN-001 byte-exact roundtrip"
                  payload got))
    (transport-close! server)
    (test-equal "TC-CONN-001 read after close is EOF"
                #t (eof-object? (transport-read! server))))
  (transport-close! client))

;; ---------------------------------------------------------------------------
;; TC-CONN-002 三个操作签名一致，TLS/WS 可替换而不改上层
;; ---------------------------------------------------------------------------
;; 一个与真实传输同接口的 mock（内存缓冲），验证上层泛型逻辑不依赖具体类型。
(define-record-type <mock-transport>
  (%make-mock-transport buf)
  mock-transport?
  (buf mock-buf mock-buf-set!))

(define (mock-read! t n)
  (let ((b (mock-buf t)))
    (if (equal? b #u8()) (eof-object) b)))

(define (mock-write! t bv)
  (mock-buf-set! t bv)
  (bytevector-length bv))

(define (mock-close! t)
  (mock-buf-set! t #u8()))

;; 上层只依赖 read/write/close 三个操作的签名，不关心底层实现类型。
(define (generic-write-then-read! w r payload write! read!)
  (write! w payload)
  (read! r 4096))

(let ((m (%make-mock-transport #u8())))
  (let ((payload (string->utf8 "mock payload")))
    (test-equal "TC-CONN-002 mock same interface"
                payload (generic-write-then-read! m m payload mock-write! mock-read!)))
  (mock-close! m)
  (test-equal "TC-CONN-002 mock close"
              #t (eof-object? (mock-read! m 0))))

;; 真实传输用同一份上层逻辑，只换三个过程。
(let-values (((client server) (pair)))
  (let ((payload (string->utf8 "generic real")))
    (test-equal "TC-CONN-002 real same interface"
                payload
                (generic-write-then-read! client server payload
                                          transport-write! transport-read!)))
  (transport-close! client)
  (transport-close! server))

;; ---------------------------------------------------------------------------
;; TC-CONN-003 对端提前关闭 → transport-write! 抛 transport-closed，不崩溃
;; ---------------------------------------------------------------------------
(let* ((listener (tcp-listen "127.0.0.1" 0))
       (port (tcp-local-port listener))
       (client-sock (tcp-connect "127.0.0.1" port))
       (server-sock (tcp-accept listener)))
  ;; 设读超时，避免对端关闭后 read 永久阻塞；超时由 transport-read! 归一为 EOF。
  (socket-timeout-set! client-sock 500)
  (tcp-close listener)
  (let ((client (make-tcp-transport client-sock))
        (server (make-tcp-transport server-sock)))
    (transport-close! server)          ; 对端提前关闭
    (test-equal "TC-CONN-003 peer EOF observed"
                #t (eof-object? (transport-read! client 16)))
    (let ((cond (test-caught (lambda ()
                               (transport-write! client (string->utf8 "x"))))))
      (test-equal "TC-CONN-003 transport-closed error"
                  #t (transport-closed-error? cond)))
    (transport-close! client)))

;; 本地已关闭后再写也必须抛 transport-closed。
(let-values (((client server) (pair)))
  (transport-close! client)
  (let ((cond (test-caught (lambda ()
                             (transport-write! client (string->utf8 "x"))))))
    (test-equal "TC-CONN-003 local closed error"
                #t (transport-closed-error? cond)))
  (transport-close! server))

(test-end "connection-transport")
