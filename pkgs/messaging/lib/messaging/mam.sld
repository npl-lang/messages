(define-library (messaging mam)
  ;; T-XEP-021 / T-MSG-005：XEP-0313 MAM 结果 XML 与 RSM 统计（字符串级，注入原始 stanza）。
  (export mam-result-xml mam-fin-xml rsm-set-xml mam-query-node? mam-query-id-of)
  (import (scheme base)
          (scheme cxr)
          (npl string)
          (messaging offline))
  (begin
    (define (attr-of s name)
      (if (and (pair? s) (pair? (cdr s)) (pair? (cadr s)) (eq? (caadr s) '@))
          (let loop ((xs (cdadr s)))
            (cond ((null? xs) #f)
                  ((eq? (caar xs) name)
                   (let ((d (cdar xs))) (if (pair? d) (car d) d)))
                  (else (loop (cdr xs)))))
          #f))

    ;; IQ 是否 MAM 查询（<query xmlns='urn:xmpp:mam:2' queryid='q1'/>）
    (define (mam-query-node? stanza)
      (let loop ((xs (cdr stanza)))
        (cond ((null? xs) #f)
              ((and (pair? (car xs)) (eq? (caar xs) 'query)
                    (string=? (or (attr-of (car xs) 'xmlns) "") "urn:xmpp:mam:2"))
               #t)
              (else (loop (cdr xs))))))

    (define (mam-query-id stanza)
      (let loop ((xs (cdr stanza)))
        (cond ((null? xs) "")
              ((and (pair? (car xs)) (eq? (caar xs) 'query))
               (or (attr-of (car xs) 'queryid) ""))
              (else (loop (cdr xs))))))

    ;; <message><result xmlns='urn:xmpp:mam:2' queryid='..' id='..'>
    ;;   <forwarded xmlns='urn:xmpp:forward:0'><delay .../><stanza/></forwarded>
    ;; </result></message>
    (define (mam-result-xml queryid stanza-id stanza-text stamp)
      (string-append
        "<message><result xmlns='urn:xmpp:mam:2' queryid='" queryid
        "' id='" stanza-id "'><forwarded xmlns='urn:xmpp:forward:0'>"
        "<delay xmlns='jabber:x:delay' stamp='" stamp "'/>"
        stanza-text "</forwarded></result></message>"))

    (define (rsm-set-xml count)
      (string-append "<set xmlns='http://jabber.org/protocol/rsm'><count>"
                     (number->string count) "</count></set>"))

    (define (mam-fin-xml queryid count complete?)
      (string-append
        "<iq type='result' id='mam'><fin xmlns='urn:xmpp:mam:2' queryid='" queryid
        "' complete='" (if complete? "true" "false") "'>"
        (rsm-set-xml count) "</fin></iq>"))

    ;; 便于 c2s 直接取 queryid
    (define mam-query-id-of mam-query-id)))
