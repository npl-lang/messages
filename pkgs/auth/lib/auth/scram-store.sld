(define-library (auth scram-store)
  ;; SCRAM 验证子存储（T-AUTH-010 / T-SCHEMA-002）：
  ;; 首次 SCRAM 登录惰性从 Argon2id 口令派生并落 scram_credentials，
  ;; 只存 salt/iterations/stored_key/server_key，不存明文口令或 SaltedPassword。
  (export derive-keys scram-verifier-load scram-verifier-store
          scram-mechanism->hash scram-default-iterations)
  (import (scheme base)
          (scheme cxr)
          (npl crypto)
          (npl binary)
          (npl dbi)
          (npl uuid)
          (storage db)
          (storage dialect)
          (storage repository)
          (rename (auth account)
                  (account-by-username account-by-username*)
                  (verify-password verify-password*)))
  (begin
    (define (scram-mechanism->hash mechanism)
      (cond ((or (eq? mechanism 'sha256)
                 (and (string? mechanism)
                      (string=? mechanism "SCRAM-SHA-256")))
             'sha256)
            ((or (eq? mechanism 'sha1)
                 (and (string? mechanism)
                      (string=? mechanism "SCRAM-SHA-1")))
             'sha1)
            (else #f)))

    (define scram-default-iterations 4096)

    ;; derive-keys : mechanism password salt iterations
    ;;             -> (values salted-password client-key stored-key server-key)
    ;; password/salt 可为字符串或 bytevector；salt 为原始字节（非 base64）。
    ;; RFC 5802 §5 / RFC 7677 §3 向量一致。
    (define (derive-keys mechanism password salt iterations)
      (let ((alg (scram-mechanism->hash mechanism)))
        (unless alg (error "unsupported SCRAM mechanism" mechanism))
        (unless (and (exact-integer? iterations) (> iterations 0))
          (error "invalid SCRAM iterations" iterations))
        (let* ((salted (crypto-pbkdf2-hmac alg password salt iterations
                                           (if (eq? alg 'sha1) 20 32)))
               (client-key (crypto-hmac alg salted (string->utf8 "Client Key")))
               (stored-key (crypto-digest alg client-key))
               (server-key (crypto-hmac alg salted (string->utf8 "Server Key"))))
          (values salted client-key stored-key server-key))))

    (define (row-ref row name)
      (let loop ((xs row))
        (cond ((null? xs) #f)
              ((string=? (if (symbol? (caar xs))
                             (symbol->string (caar xs))
                             (caar xs))
                         name)
               (cdar xs))
              (else (loop (cdr xs))))))

    ;; scram-verifier-load : storage domain username mechanism -> row-alist | #f
    (define (scram-verifier-load st domain username mechanism)
      (let ((acct (account-by-username* st domain username)))
        (if (not acct)
            #f
            (repo-one st "scram_credentials"
                      (list (cons 'account_id (row-ref acct "id"))
                            (cons 'mechanism mechanism))))))

    ;; scram-verifier-store : storage domain username password mechanism -> row-alist | #f
    ;; 口令错误/账户不存在返回 #f（不生成验证子）；已有则返回现有行；
    ;; 否则惰性派生唯一 salt 并插入，重复插入竞态下回读已提交行。
    (define (scram-verifier-store st domain username password mechanism)
      (unless (scram-mechanism->hash mechanism)
        (error "unsupported SCRAM mechanism" mechanism))
      (if (not (verify-password* st domain username password))
          #f
          (let ((existing (scram-verifier-load st domain username mechanism)))
            (if existing
                existing
                (let* ((acct (account-by-username* st domain username))
                       (account-id (row-ref acct "id"))
                       (salt-bv (crypto-random-bytes 16))
                       (salt (base64-encode salt-bv))
                       (iterations scram-default-iterations))
                  (call-with-values
                    (lambda () (derive-keys mechanism password salt-bv iterations))
                    (lambda (_salted _client-key stored-key server-key)
                      (guard (e ((dbi-error? e)
                                 (or (scram-verifier-load st domain username mechanism)
                                     (raise e))))
                        (repo-insert! st "scram_credentials"
                          (list (cons 'account_id account-id)
                                (cons 'mechanism mechanism)
                                (cons 'salt salt)
                                (cons 'iterations iterations)
                                (cons 'stored_key (base64-encode stored-key))
                                (cons 'server_key (base64-encode server-key))
                                (cons 'created_at (now-ms)))))
                      (scram-verifier-load st domain username mechanism))))))))))
