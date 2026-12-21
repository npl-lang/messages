(define-library (auth argon2)
  ;; Argon2id 口令哈希（T-AUTH-001）：基于 (npl crypto) 的 crypto-argon2id，
  ;; 输出 PHC 字符串格式 $argon2id$v=19$m=...,t=...,p=...$<salt>$<hash>，
  ;; 每次用 crypto-random-bytes 生成新 salt（TC-AUTH-005）。
  (export hash-password verify-password parse-phc)
  (import (scheme base)
          (scheme cxr)
          (npl crypto)
          (npl binary)
          (npl string))
  (begin
    ;; 参数：64 MiB 内存、3 轮、1 并行、32 字节输出。
    ;; 本地 splitter（npl string 无 string-split）。
    (define (split-on s ch)
      (let ((n (string-length s)))
        (let loop ((i 0) (start 0) (acc '()))
          (cond ((= i n) (reverse (cons (substring s start n) acc)))
                ((char=? (string-ref s i) ch)
                 (loop (+ i 1) (+ i 1) (cons (substring s start i) acc)))
                (else (loop (+ i 1) start acc))))))

    (define M-COST 65536)
    (define T-COST 3)
    (define P-COST 1)
    (define HASH-LEN 32)
    (define SALT-LEN 16)

    ;; hash-password : string -> PHC string
    (define (hash-password password)
      (let* ((salt (crypto-random-bytes SALT-LEN))
             (hash (crypto-argon2id password salt M-COST T-COST P-COST HASH-LEN))
             (sb64 (base64-encode salt))
             (hb64 (base64-encode hash)))
        (string-append
          "$argon2id$v=19$m=" (number->string M-COST)
          ",t=" (number->string T-COST)
          ",p=" (number->string P-COST)
          "$" sb64 "$" hb64)))

    ;; parse-phc : PHC string -> (values m t p salt-b64 hash-b64) | #f
    (define (parse-phc phc)
      (guard (_ (else #f))
        (unless (and (string? phc) (string-prefix? "$argon2id$" phc))
          (error "parse-phc: not argon2id"))
        (let* ((parts (split-on phc #\$))
               ;; parts: ("$" "argon2id" "v=19" "m=...,t=...,p=..." "salt" "hash")
               (_ (unless (>= (length parts) 6) (error "parse-phc: malformed")))
               (params (list-ref parts 3))
               (salt (list-ref parts 4))
               (hashstr (list-ref parts 5)))
          (let ((m #f) (t #f) (p #f))
            (for-each
              (lambda (kv)
                (let ((eq (string-index kv #\=)))
                  (when eq
                    (let ((k (substring kv 0 eq))
                          (v (string->number (substring kv (+ eq 1) (string-length kv)))))
                      (cond ((string=? k "m") (set! m v))
                            ((string=? k "t") (set! t v))
                            ((string=? k "p") (set! p v)))))))
              (split-on params #\,))
            (if (and m t p salt hashstr)
                (list m t p salt hashstr)
                #f)))))

    ;; verify-password : password PHC-string -> #t/#f
    (define (verify-password password phc)
      (let ((r (parse-phc phc)))
        (if (not r)
            #f
            (let ((m (list-ref r 0)) (t (list-ref r 1)) (p (list-ref r 2))
                  (salt-b64 (list-ref r 3)) (hash-b64 (list-ref r 4)))
              (guard (_ (else #f))
                (let* ((salt (base64-decode salt-b64))
                       (expected (base64-decode hash-b64))
                       (actual (crypto-argon2id password salt m t p
                                                 (bytevector-length expected))))
                  (crypto-constant-time=? actual expected)))))))
    ))
