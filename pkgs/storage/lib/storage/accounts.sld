(define-library (storage accounts)
  ;; 账户仓储（T-STOR-003）：账号身份的领域仓储，domain+username 唯一。
  ;; 复用通用仓储助手，SQL 差异由 dialect 层统一处理。
  (export account-create! account-by-username account-disable!)
  (import (scheme base)
          (npl uuid)
          (storage db)
          (storage repository)
          (storage dialect))
  (begin
    ;; 取列值：dbi-query-alist 的列名可能是字符串或符号。
    (define (col-of row name)
      (let loop ((xs row))
        (cond ((null? xs) #f)
              ((string=? (if (symbol? (caar xs))
                             (symbol->string (caar xs))
                             (caar xs))
                         name)
               (cdar xs))
              (else (loop (cdr xs))))))

    ;; 取账户 id（内部辅助，供 disable 用）。
    (define (account-id st domain username)
      (let ((row (account-by-username st domain username)))
        (and row (col-of row "id"))))

    ;; account-create! : storage domain username [kind] -> id（UUID v7 文本）
    ;; 默认 kind="human"、status="active"；重复 (domain,username) 抛 dbi-error(23505)。
    (define (account-create! st domain username . maybe-kind)
      (let* ((kind (if (null? maybe-kind) "human" (car maybe-kind)))
             (now (now-ms))
             (fields (list (cons 'domain domain)
                           (cons 'username username)
                           (cons 'kind kind)
                           (cons 'status "active")
                           (cons 'created_at now)
                           (cons 'updated_at now))))
        (repo-insert! st "accounts" fields)))

    ;; account-by-username : storage domain username -> row-alist | #f
    (define (account-by-username st domain username)
      (repo-one st "accounts"
                (list (cons 'domain domain) (cons 'username username))))

    ;; account-disable! : storage domain username -> #t
    ;; 账户不存在时抛明确错误，不静默改 0 行。
    (define (account-disable! st domain username)
      (let ((id (account-id st domain username)))
        (unless id (error "account-disable!: account not found" domain username))
        (repo-update! st "accounts" id
                      (list (cons 'status "disabled")
                            (cons 'updated_at (now-ms))))))))
