(define-library (web sse)
  ;; Server-Sent Events 增量解析（块 -> 事件 alist）。
  (export parse-sse-events)
  (import (scheme base) (scheme write))
  (begin
    (define (split-lines s)
      (let ((n (string-length s)))
        (let loop ((i 0) (start 0) (acc '()))
          (cond ((= i n) (reverse (cons (substring s start i) acc)))
                ((char=? (string-ref s i) #\newline)
                 (loop (+ i 1) (+ i 1)
                       (cons (substring s start i) acc)))
                (else (loop (+ i 1) start acc))))))

    (define (parse-field line)
      (let ((n (string-length line)))
        (let loop ((i 0))
          (cond ((>= i n) #f)
                ((char=? (string-ref line i) #\:)
                 (let ((name (substring line 0 i))
                       (rest (substring line (+ i 1) n)))
                   ;; SSE 规范：以 ':' 开头的行是注释，忽略（TC-WEB-011）。
                   (if (= i 0)
                       #f
                       (if (and (< (+ i 1) n)
                                (char=? (string-ref rest 0) #\space))
                           (cons (string->symbol name) (substring rest 1 (string-length rest)))
                           (cons (string->symbol name) rest)))))
                (else (loop (+ i 1)))))))

    (define (parse-block lines)
      ;; lines 按出现顺序传入；保持字段顺序，忽略空行与注释（parse-field 返回 #f）。
      (let loop ((ls lines) (acc '()))
        (cond ((null? ls) (reverse acc))
              ((string=? (car ls) "") (loop (cdr ls) acc))
              (else
               (let ((f (parse-field (car ls))))
                 (loop (cdr ls) (if f (cons f acc) acc)))))))

    (define (finish-block block acc)
      ;; 只有注释/空行的 block 解析后为空，不产生事件（TC-WEB-011）。
      (if (null? block)
          acc
          (let ((ev (parse-block (reverse block))))
            (if (null? ev) acc (cons ev acc)))))

    (define (parse-sse-events text)
      ;; block 以逆序累积（cons 到头部），交给 parse-block 前先 reverse 回出现顺序。
      (let loop ((lines (split-lines text)) (block '()) (acc '()))
        (cond ((null? lines) (reverse (finish-block block acc)))
              ((string=? (car lines) "")
               (loop (cdr lines) '() (finish-block block acc)))
              (else (loop (cdr lines) (cons (car lines) block) acc)))))))
