(define-library (auth verify)
  ;; 统一认证框架（T-AUTH-011）：机制→验证子分派、authzid 规范化、
  ;; 失败码统一（未知用户/错口令均返回 not-authorized，避免用户枚举）。
  (export verify-auth verify-plain-credential authzid-normalize
          auth-failure auth-error)
  (import (scheme base)
          (scheme cxr)
          (npl binary))
  (begin
    (define auth-failure 'not-authorized)

    (define (auth-error reason)
      (case reason
        ((invalid-authzid) 'invalid-authzid)
        ((encryption-required) 'encryption-required)
        (else auth-failure)))

    ;; authzid-normalize : authzid authcid -> authcid | 'invalid-authzid
    ;; 空 authzid 表示.authcid 自身；否则必须与 authcid 完全一致。
    (define (authzid-normalize authzid authcid)
      (cond ((or (not authzid) (string=? authzid "")) authcid)
            ((string=? authzid authcid) authcid)
            (else 'invalid-authzid)))

    ;; PLAIN: base64(\0authzid\0authcid\0passwd)
    (define (verify-plain-credential data verify)
      (guard (e (else auth-failure))
        (let* ((s (utf8->string (base64-decode data)))
               (parts (split-nul s)))
          (if (< (length parts) 3)
              auth-failure
              (let ((authzid (car parts))
                    (authcid (cadr parts))
                    (passwd (caddr parts)))
                (let ((norm (authzid-normalize authzid authcid)))
                  (if (eq? norm 'invalid-authzid)
                      'invalid-authzid
                      (if (verify norm passwd) #t auth-failure))))))))

    ;; verify-auth : mechanism authzid authcid credential verifiers -> #t | 条件符号
    ;; verifiers alist: (plain . proc) (scram . proc) (external . proc)
    ;; proc 约定：plain (user pass -> #t/#f)；scram/external (authzid authcid cred -> #t/#f)
    (define (verify-auth mechanism authzid authcid credential verifiers)
      (let ((norm (authzid-normalize authzid authcid)))
        (if (eq? norm 'invalid-authzid)
            'invalid-authzid
            (let* ((key (cond ((string=? mechanism "PLAIN") 'plain)
                              ((or (string=? mechanism "SCRAM-SHA-256")
                                   (string=? mechanism "SCRAM-SHA-256-PLUS")
                                   (string=? mechanism "SCRAM-SHA-1")
                                   (string=? mechanism "SCRAM-SHA-1-PLUS")) 'scram)
                              ((string=? mechanism "EXTERNAL") 'external)
                              (else #f)))
                   (p (and key (assq key verifiers))))
              (if (not p)
                  auth-failure
                  (let ((ok (if (eq? key 'plain)
                                ((cdr p) norm credential)
                                ((cdr p) norm authcid credential))))
                    (if ok #t auth-failure)))))))

    (define (split-nul s)
      (let ((n (string-length s)))
        (let loop ((i 0) (start 0) (acc '()))
          (cond ((= i n) (reverse (cons (substring s start n) acc)))
                ((char=? (string-ref s i) (integer->char 0))
                 (loop (+ i 1) (+ i 1) (cons (substring s start i) acc)))
                (else (loop (+ i 1) start acc))))))))
