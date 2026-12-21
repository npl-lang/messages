(define-library (auth account)
  ;; 账户领域层（T-AUTH-001）：组合 storage/accounts（身份）与 account_credentials
  ;; （Argon2id 哈希）。create-account 同时写两表；verify-password 取哈希比对。
  (export create-account account-by-username verify-password)
  (import (scheme base)
          (npl dbi)
          (storage db)
          (storage dialect)
          (rename (storage accounts) (account-by-username storage-account-by-username))
          (storage repository)
          (rename (auth argon2)
                  (verify-password argon2-verify)
                  (hash-password argon2-hash)))
  (begin
    ;; 从行 alist 取值：列名可能是符号或字符串。
    (define (row-ref row name)
      (let loop ((xs row))
        (cond ((null? xs) #f)
              ((string=? (if (symbol? (caar xs))
                             (symbol->string (caar xs))
                             (caar xs))
                         name)
               (cdar xs))
              (else (loop (cdr xs))))))

    ;; create-account : storage domain username password -> account-id
    ;; 两表写入（accounts + account_credentials）置于单事务，避免半状态。
    ;; 重复 (domain,username) 由唯一约束抛 dbi-error（23505）。
    (define (create-account st domain username password)
      (let* ((hash (argon2-hash password))
             (now (now-ms))
             (conn (storage-conn st)))
        (dbi-with-transaction
          conn
          (lambda (c)
            (let ((account-id
                    (repo-insert! st "accounts"
                      (list (cons 'domain domain)
                            (cons 'username username)
                            (cons 'kind "human")
                            (cons 'status "active")
                            (cons 'created_at now)
                            (cons 'updated_at now)))))
              (repo-insert! st "account_credentials"
                (list (cons 'account_id account-id)
                      (cons 'argon2_hash hash)
                      (cons 'created_at now)))
              account-id)))))

    ;; account-by-username : storage domain username -> row-alist | #f
    (define (account-by-username st domain username)
      (storage-account-by-username st domain username))

    ;; verify-password : storage domain username password -> #t/#f
    (define (verify-password st domain username password)
      (let ((acct (account-by-username st domain username)))
        (if (not acct)
            #f
            (let ((account-id (row-ref acct "id")))
              (let ((cred (repo-one st "account_credentials"
                                    (list (cons 'account_id account-id)))))
                (if cred
                    (argon2-verify password (row-ref cred "argon2_hash"))
                    #f))))))))
