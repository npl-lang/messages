(define-library (storage repository)
  ;; 通用仓储助手（T-STOR-002）：把重复的 INSERT/UPDATE/SELECT 封装起来，
  ;; 统一处理占位符改写（SQLite ? / PG $n）、JSON 以 TEXT 存、布尔 0/1、
  ;; UTC epoch ms 时间戳与 UUID v7 主键。上层业务（认证、消息、作业）只需
  ;; 传字段名/值，不再各自手写 SQL。
  (export repo-insert! repo-update! repo-one repo-list)
  (import (scheme base)
          (scheme cxr)
          (npl json)
          (npl uuid)
          (npl dbi)
          (storage dialect)
          (storage db))
  (begin
    ;; 值编码：布尔→0/1；pair/空表→JSON TEXT；其余（字符串/数字/字节向量）原样。
    (define (encode-value v)
      (cond ((boolean? v) (bool->int v))
            ((or (pair? v) (null? v)) (json->string v))
            (else v)))

    (define (sql-of st sql)
      (rewrite-placeholders (storage-dialect st) sql))

    (define (join-strings xs sep)
      (let loop ((ys xs) (parts '()))
        (if (null? ys)
            (if (null? parts) "" (apply string-append (reverse parts)))
            (loop (cdr ys)
                  (cons (if (null? parts) (car ys) (string-append sep (car ys)))
                        parts)))))

    ;; 字段名与值来自 alist：((col . val) ...)。允许用符号或字符串字段名。
    (define (col-name x)
      (if (symbol? x) (symbol->string x) x))

    ;; 生成 WHERE 子句与值：列名=? 以 AND 连接。
    (define (where-clause where)
      (if (null? where)
          (cons "" '())
          (let ((cols (map (lambda (p) (col-name (car p))) where))
                (vals (map (lambda (p) (encode-value (cdr p))) where)))
            (cons (string-append " WHERE "
                                 (join-strings (map (lambda (c) (string-append c "=?")) cols)
                                               " AND "))
                  vals))))

    ;; repo-insert! : storage table alist -> id 字符串
    ;; 未提供 id / created_at 时自动生成 UUID v7 文本与 UTC 毫秒整数。
    (define (repo-insert! st table fields)
      (let* ((id (let ((p (assq 'id fields)))
                   (if p (cdr p) (uuid->string (uuid-v7)))))
             (fields (if (assq 'id fields)
                         fields
                         (cons (cons 'id id) fields)))
             (fields (if (assq 'created_at fields)
                         fields
                         (cons (cons 'created_at (now-ms)) fields)))
             (cols (map (lambda (p) (col-name (car p))) fields))
             (vals (map (lambda (p) (encode-value (cdr p))) fields))
             (sql (string-append "INSERT INTO " table " ("
                                 (join-strings cols ",") ") VALUES ("
                                 (join-strings (map (lambda (_) "?") cols) ",") ")")))
        (dbi-exec (storage-conn st) (sql-of st sql) vals)
        id))

    ;; repo-update! : storage table id alist -> #t
    (define (repo-update! st table id fields)
      (if (null? fields)
          #t
          (let* ((cols (map (lambda (p) (col-name (car p))) fields))
                 (vals (map (lambda (p) (encode-value (cdr p))) fields))
                 (sql (string-append "UPDATE " table " SET "
                                     (join-strings (map (lambda (c) (string-append c "=?")) cols) ",")
                                     " WHERE id=?")))
            (dbi-exec (storage-conn st) (sql-of st sql) (append vals (list id)))
            #t)))

    ;; repo-one : storage table where-alist -> row-alist | #f
    (define (repo-one st table where)
      (let* ((wc (where-clause where))
             (sql (string-append "SELECT * FROM " table (car wc) " LIMIT 1"))
             (rows (dbi-query-alist (storage-conn st) (sql-of st sql) (cdr wc))))
        (if (null? rows) #f (car rows))))

    ;; repo-list : storage table where-alist page page-size -> row-alist 列表
    ;; page 从 0 起；page=999 越界返回空表；page-size<0 抛 "invalid page size"。
    (define (repo-list st table where page page-size)
      (unless (and (integer? page-size) (>= page-size 0))
        (error "invalid page size" page-size))
      (unless (and (integer? page) (>= page 0))
        (error "invalid page" page))
      (let* ((wc (where-clause where))
             (sql (string-append "SELECT * FROM " table (car wc)
                                 " ORDER BY created_at ASC LIMIT ? OFFSET ?"))
             (rows (dbi-query-alist (storage-conn st) (sql-of st sql)
                                    (append (cdr wc) (list page-size (* page page-size))))))
        rows))))
