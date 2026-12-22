(define-library (connection tls-io)
  ;; T-CONN-004 / T-ENC-003：基于 (npl tls) 异步 memory-BIO 会话的 STARTTLS I/O。
  ;; 明文 socket 字节 → tls-session-feed!；会话输出 → tls-session-drain! → socket。
  ;; 所有者在自己的虚拟线程内独占 sess（ADR-0003 单所有者）。
  (export tls-policy tls-policy? tls-policy-config tls-policy-available?
          tls-drain-all! tls-handshake-loop!
          tls-read-chunk tls-write-all!
          tls-session-info)
  (import (scheme base)
          (npl fs)
          (npl net)
          (npl tls))
  (begin
    (define-record-type <tls-policy>
      (%make-tls-policy config cert-file key-file) tls-policy?
      (config tls-policy-config)
      (cert-file tls-policy-cert-file)
      (key-file tls-policy-key-file))

    ;; cert/key 为文件路径或 PEM 内容；缺失/不可读或 TLS 不可用时返回 #f 策略（不抛错）。
    (define (tls-policy cert-file key-file)
      (if (and (string? cert-file) (string? key-file)
               (fs-exists? cert-file) (fs-exists? key-file)
               (tls-available?))
          (guard (e (else #f))
            (%make-tls-policy
              (make-tls-server-config 'certificate-chain cert-file
                                      'private-key key-file
                                      'min-version 'tls1.2)
              cert-file key-file))
          #f))

    (define (tls-policy-available? p) (and (tls-policy? p) (tls-policy-config p) #t))

    ;; 把会话内待输出的 TLS 记录全部写到 socket。
    (define (tls-drain-all! sess sock)
      (let ((buf (make-bytevector 16384)))
        (let loop ()
          (let ((n (tls-session-drain! sess buf)))
            (when (> n 0)
              (socket-write-all sock (bytevector-copy buf 0 n))
              (loop))))))

    ;; read-chunk : (-> bytevector | 'timeout | eof-object)
    ;; 握手：喂入明文 socket 字节 → handshake! → drain 输出，直到 'ok。
    (define (tls-handshake-loop! sess sock read-chunk)
      (let loop ((chunk (read-chunk)))
        (when (and (bytevector? chunk) (> (bytevector-length chunk) 0))
          (tls-session-feed! sess chunk))
        (let ((st (tls-session-handshake! sess)))
          (tls-drain-all! sess sock)
          (cond ((eq? st 'ok) #t)
                (else (loop (read-chunk)))))))

    ;; 握手后读：raw 为 socket 读到的 TLS 记录（或 'timeout/eof）。
    ;; 返回解密后的 bytevector / #f / 'timeout / eof 标记。
    (define (tls-read-chunk sess raw)
      (if (bytevector? raw)
          (begin (tls-session-feed! sess raw) #f)
          raw)
      ;; feed 后尝试读取解密数据
      (let ((buf (make-bytevector 4096)))
        (let ((r (tls-session-read! sess buf)))
          (cond ((and (integer? r) (> r 0)) (bytevector-copy buf 0 r))
                ((eq? raw 'timeout) 'timeout)
                ((eof-object? raw) raw)
                (else #f)))))

    ;; 加密并写出一个 SXML stanza 的字节（字节级明文输入）。
    (define (tls-write-all! sess sock bv)
      (tls-session-write! sess bv)
      (tls-drain-all! sess sock))

    (define (tls-session-info sess)
      (list (cons 'protocol (tls-session-protocol-version sess))
            (cons 'cipher (tls-session-cipher-suite sess))
            (cons 'sni (tls-session-sni sess))
            (cons 'channel-binding (tls-session-channel-binding sess))))))
