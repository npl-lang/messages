(define-library (storage archive)
  ;; T-STOR-009 归档仓储（I2）：archive-append!/archive-query。
  ;; 归档是 MAM(XEP-0313)/RSM(XEP-0059) 的唯一数据入口：
  ;;   * id 与缺省 stanza_id 都是服务端生成的 UUID v7 文本（可排序、全局唯一）；
  ;;   * stanza_id 有 (owner, stanza_id) 唯一索引，重复插入由 DBI 抛错，绝不静默吞掉；
  ;;   * ts 为 UTC epoch 毫秒整数；占位符经 (storage dialect) 改写，兼容 SQLite/PG；
  ;;   * stanza 原始 XML 文本按无损回放列保存，不解析、不重写。
  (export archive-append! archive-query
          archive-result-rows archive-result-first archive-result-last
          archive-result-count)
  (import (scheme base)
          (scheme cxr)
          (npl dbi)
          (npl uuid)
          (storage db)
          (storage dialect))
  (begin
    (define (sql-of st sql)
      (rewrite-placeholders (storage-dialect st) sql))

    (define (conn st) (storage-conn st))

    (define (opt key opts default)
      (let ((p (assq key opts))) (if p (cdr p) default)))

    (define (row-ref row name)
      (let loop ((xs row))
        (cond ((null? xs) #f)
              ((string=? (if (symbol? (caar xs))
                             (symbol->string (caar xs))
                             (caar xs))
                         name)
               (cdar xs))
              (else (loop (cdr xs))))))

    (define (join-strings xs sep)
      (let loop ((ys xs) (parts '()))
        (if (null? ys)
            (if (null? parts) "" (apply string-append (reverse parts)))
            (loop (cdr ys)
                  (cons (if (null? parts) (car ys) (string-append sep (car ys)))
                        parts)))))

    ;; archive-append! st owner peer direction ts stanza-text [stanza-id [source]] -> stanza-id
    ;; 显式 stanza-id 仅供测试/回放校验唯一约束；正常路径缺省由服务端生成 UUID v7。
    (define (archive-append! st owner peer direction ts stanza-text . maybe)
      (let* ((given (if (pair? maybe) (car maybe) #f))
             (sid (if given given (uuid->string (uuid-v7))))
             (source (if (and (pair? maybe) (pair? (cdr maybe)))
                         (cadr maybe)
                         "c2s"))
             (id (uuid->string (uuid-v7))))
        (dbi-exec (conn st)
          (sql-of st
            (string-append
              "INSERT INTO archive_messages "
              "(id, owner, peer, direction, ts, stanza, stanza_id, source) "
              "VALUES (?,?,?,?,?,?,?,?)"))
          (list id owner peer direction ts stanza-text sid source))
        sid))

    ;; WHERE 构造：owner 恒等；可选 peer / from / to；paginate? 时追加 before / after。
    ;; 返回 (sql . vals)，vals 顺序与占位符一致。
    (define (where-clause owner opts paginate?)
      (let ((clauses (list "owner=?"))
            (vals (list owner)))
        (define (add! clause v)
          (set! clauses (cons clause clauses))
          (set! vals (cons v vals)))
        (let ((peer (opt 'peer opts #f)))
          (when peer (add! "peer=?" peer)))
        (let ((from (opt 'from opts #f)))
          (when from (add! "ts>=?" from)))
        (let ((to (opt 'to opts #f)))
          (when to (add! "ts<=?" to)))
        (when paginate?
          (let ((before (opt 'before opts #f)))
            (when before (add! "stanza_id<?" before)))
          (let ((after (opt 'after opts #f)))
            (when after (add! "stanza_id>?" after))))
        (cons (join-strings (reverse clauses) " AND ") (reverse vals))))

    ;; 结果对象：((rows . ...) (first . sid|#f) (last . sid|#f) (count . n))
    ;; count 是过滤条件（peer/窗口）下的总数，不受 before/after/max/index 影响。
    (define (archive-query st owner . maybe-opts)
      (let* ((opts (if (pair? maybe-opts) (car maybe-opts) '()))
             (base (where-clause owner opts #f))
             (cnt (dbi-query-one
                    (conn st)
                    (sql-of st (string-append
                                 "SELECT COUNT(*) FROM archive_messages WHERE " (car base)))
                    (cdr base)))
             (count (if cnt (vector-ref cnt 0) 0))
             (page (where-clause owner opts #t))
             (max (opt 'max opts #f))
             (index (opt 'index opts #f))
             (before (opt 'before opts #f)))
        (when (and index (not max))
          (error "archive-query: index requires max"))
        (let* (;; <before> 取紧邻锚点之前的 max 条，倒序取回后反转为正序。
               (sql (string-append
                      "SELECT * FROM archive_messages WHERE " (car page)
                      (if before
                          " ORDER BY ts DESC, stanza_id DESC"
                          " ORDER BY ts ASC, stanza_id ASC")))
               (vals (cdr page))
               (sql (if max (string-append sql " LIMIT ?") sql))
               (vals (if max (append vals (list max)) vals))
               (sql (if index (string-append sql " OFFSET ?") sql))
               (vals (if index (append vals (list index)) vals))
               (rows0 (dbi-query-alist (conn st) (sql-of st sql) vals))
               (rows (if before (reverse rows0) rows0))
               (sids (map (lambda (r) (row-ref r "stanza_id")) rows)))
          (list (cons 'rows rows)
                (cons 'first (if (null? sids) #f (car sids)))
                (cons 'last (if (null? sids) #f (car (reverse sids))))
                (cons 'count count)))))

    (define (result-ref r key)
      (let ((p (assq key r))) (if p (cdr p) #f)))

    (define (archive-result-rows r) (or (result-ref r 'rows) '()))
    (define (archive-result-first r) (result-ref r 'first))
    (define (archive-result-last r) (result-ref r 'last))
    (define (archive-result-count r) (or (result-ref r 'count) 0))
    ))
