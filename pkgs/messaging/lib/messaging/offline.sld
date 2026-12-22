(define-library (messaging offline)
  ;; T-MSG-004 / T-MSG-005：离线消息与 MAM 归档（XEP-0160/0203/0313 基础）。
  ;; 全部经 (storage repository)/(npl dbi)，时间戳 UTC epoch 毫秒整数、ID UUID v7。
  (export archive-message! store-offline! fetch-offline! offline-count
          mam-records delay-stamp with-delay-stamp with-from-attr)
  (import (scheme base)
          (scheme cxr)
          (npl dbi)
          (npl string)
          (npl time)
          (npl uuid)
          (storage db)
          (storage dialect)
          (storage repository))
  (begin
    (define (row-ref row name)
      (let loop ((xs row))
        (cond ((null? xs) #f)
              ((string=? (if (symbol? (caar xs))
                             (symbol->string (caar xs))
                             (caar xs))
                         name)
               (cdar xs))
              (else (loop (cdr xs))))))

    ;; archive_messages 用 ts 而非 created_at，不走 repo-insert! 的自动列。
    (define (archive-message! st owner peer direction ts stanza-text stanza-id source)
      (dbi-exec (storage-conn st)
        (rewrite-placeholders (storage-dialect st)
          "INSERT INTO archive_messages (id, owner, peer, direction, ts, stanza, stanza_id, source) VALUES (?,?,?,?,?,?,?,?)")
        (list (uuid->string (uuid-v7)) owner peer direction ts
              stanza-text stanza-id source)))

    (define (store-offline! st owner sender stanza-text)
      (repo-insert! st "offline_messages"
        (list (cons 'owner owner)
              (cons 'sender sender)
              (cons 'stanza stanza-text))))

    ;; 返回 ((stanza . created-at) ...) 并删除（顺序敏感）。
    (define (fetch-offline! st owner)
      (let* ((conn (storage-conn st))
             (rows (dbi-query-alist conn
                     "SELECT id, sender, stanza, created_at FROM offline_messages WHERE owner=? ORDER BY created_at ASC"
                     (list owner)))
             (result (map (lambda (r)
                            (cons (row-ref r "stanza") (row-ref r "created_at")))
                          rows)))
        (when (not (null? rows))
          (dbi-exec conn "DELETE FROM offline_messages WHERE owner=?" (list owner)))
        result))

    (define (offline-count st owner)
      (let ((row (dbi-query-one (storage-conn st)
                   "SELECT COUNT(*) FROM offline_messages WHERE owner=?" (list owner))))
        (if row (vector-ref row 0) 0)))

    ;; MAM 记录：按 ts 升序，可选 peer 过滤。
    (define (mam-records st owner . maybe-peer)
      (let* ((conn (storage-conn st))
             (peer (if (null? maybe-peer) #f (car maybe-peer))))
        (if peer
            (dbi-query-alist conn
              "SELECT * FROM archive_messages WHERE owner=? AND peer=? ORDER BY ts ASC"
              (list owner peer))
            (dbi-query-alist conn
              "SELECT * FROM archive_messages WHERE owner=? ORDER BY ts ASC"
              (list owner)))))

    (define (pad n width)
      (let ((s (number->string n)))
        (string-append (make-string (- width (string-length s)) #\0) s)))

    ;; UTC epoch ms -> XEP-0203 时间戳 "YYYY-MM-DDThh:mm:ss.sssZ"
    (define (delay-stamp ms)
      (let* ((sec (quotient ms 1000))
             (nanos (* 1000000 (remainder ms 1000)))
             (d (time-utc->date (make-time time-utc nanos sec) 0)))
        (string-append (pad (date-year d) 4) "-"
                       (pad (date-month d) 2) "-"
                       (pad (date-day d) 2) "T"
                       (pad (date-hour d) 2) ":"
                       (pad (date-minute d) 2) ":"
                       (pad (date-second d) 2) "."
                       (pad (quotient nanos 1000000) 3) "Z")))

    ;; 在 <message ...> 开标签后插入 <delay xmlns='jabber:x:delay' stamp='...'/>。
    (define (with-delay-stamp stanza-text stamp)
      (let ((gt (string-index stanza-text #\>)))
        (if (not gt)
            stanza-text
            (string-append
              (substring stanza-text 0 (+ gt 1))
              "<delay xmlns='jabber:x:delay' stamp='" stamp "'/>"
              (substring stanza-text (+ gt 1) (string-length stanza-text))))))

    ;; 在 <message ...> 开标签内补 from='发送者 full JID'（离线投递用）。
    (define (with-from-attr stanza-text jid)
      (let ((gt (string-index stanza-text #\>)))
        (if (not gt)
            stanza-text
            (string-append (substring stanza-text 0 gt)
                           " from='" jid "'"
                           (substring stanza-text gt (string-length stanza-text))))))

    (define (string-index s ch)
      (let ((n (string-length s)))
        (let loop ((i 0))
          (cond ((>= i n) #f)
                ((char=? (string-ref s i) ch) i)
                (else (loop (+ i 1)))))))))
