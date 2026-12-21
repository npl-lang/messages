(define-library (dns wire)
  ;; DNS 线格式编解码：查询构造、响应解析、RDATA 转换。
  (export type-a type-ns type-cname type-txt type-aaaa type-srv
          class-in encode-query decode-response parse-name
          ip4->string ip6->string
          a-rdata->string aaaa-rdata->string
          txt-rdata->strings srv-rdata->record)
  (import (scheme base)
          (scheme cxr)
          (scheme write)
          (npl binary))
  (begin
    (define type-a 1)
    (define type-ns 2)
    (define type-cname 5)
    (define type-txt 16)
    (define type-aaaa 28)
    (define type-srv 33)
    (define class-in 1)

    (define (split-dots s)
      (let ((n (string-length s)))
        (let loop ((i 0) (start 0) (acc '()))
          (if (= i n)
              (if (> i start) (reverse (cons (substring s start i) acc)) (reverse acc))
              (if (char=? (string-ref s i) #\.)
                  (loop (+ i 1) (+ i 1) (cons (substring s start i) acc))
                  (loop (+ i 1) start acc))))))

    (define (join-dots parts)
      (if (null? parts)
          ""
          (let loop ((ps (cdr parts)) (acc (car parts)))
            (if (null? ps) acc (loop (cdr ps) (string-append acc "." (car ps)))))))

    (define (encode-query name qtype . maybe-id)
      (let ((id (if (null? maybe-id) 4660 (car maybe-id)))
            (b (make-bytevector-builder 64)))
        (write-u16 b id 'big)
        (write-u16 b #x0100 'big)          ; RD
        (write-u16 b 1 'big)               ; QDCOUNT
        (write-u16 b 0 'big)
        (write-u16 b 0 'big)
        (write-u16 b 0 'big)
        (for-each
          (lambda (label)
            (let ((bytes (string->utf8 label)))
              (when (> (bytevector-length bytes) 63)
                (error "encode-query: label too long" label))
              (write-u8 b (bytevector-length bytes))
              (write-bytes b bytes)))
          (split-dots name))
        (write-u8 b 0)
        (write-u16 b qtype 'big)
        (write-u16 b class-in 'big)
        (bytevector-builder->bytevector b)))

    ;; 返回 (values name next-offset)，支持 RFC 1035 压缩指针。
    (define (parse-name bv offset)
      (let loop ((i offset) (parts '()) (end #f))
        (let ((len (bytevector-u8-ref bv i)))
          (cond
            ((= len 0)
             (values (join-dots parts) (or end (+ i 1))))
            ((>= len #xC0)
             (let* ((ptr (+ (* (- len #xC0) 256)
                            (bytevector-u8-ref bv (+ i 1))))
                    (next (+ i 2)))
               (let-values (((target _) (parse-name bv ptr)))
                 (values target (or end next)))))
            (else
             (loop (+ i 1 len)
                   (cons (utf8->string
                           (bytevector-copy bv (+ i 1) (+ i 1 len)))
                         parts)
                   end))))))

    (define (hex2 n)
      (let ((s (number->string n 16)))
        (if (= (string-length s) 1) (string-append "0" s) s)))

    (define (ip4->string bv)
      (let loop ((i 0) (acc '()))
        (if (= i 4)
            (join-dots (reverse acc))
            (loop (+ i 1) (cons (number->string (bytevector-u8-ref bv i)) acc)))))

    (define (ip6->string bv)
      (let loop ((i 0) (acc '()))
        (if (= i 16)
            (join-dots (reverse acc))
            (let* ((hi (bytevector-u8-ref bv (* 2 i)))
                   (lo (bytevector-u8-ref bv (+ (* 2 i) 1))))
              (loop (+ i 1)
                    (cons (string-append (hex2 hi) (hex2 lo)) acc))))))

    (define (a-rdata->string rdata) (ip4->string rdata))

    (define (aaaa-rdata->string rdata) (ip6->string rdata))

    (define (txt-rdata->strings rdata)
      (let ((n (bytevector-length rdata)))
        (let loop ((i 0) (acc '()))
          (if (>= i n)
              (reverse acc)
              (let ((len (bytevector-u8-ref rdata i)))
                (if (> (+ i 1 len) n)
                    (reverse acc)
                    (loop (+ i 1 len)
                          (cons (utf8->string
                                  (bytevector-copy rdata (+ i 1) (+ i 1 len)))
                                acc))))))))

    (define (srv-rdata->record rdata)
      (let* ((priority (bytevector-u16-ref rdata 0 'big))
             (weight (bytevector-u16-ref rdata 2 'big))
             (port (bytevector-u16-ref rdata 4 'big))
             (target (car (parse-name rdata 6))))
        (list (cons 'priority priority)
              (cons 'weight weight)
              (cons 'port port)
              (cons 'target target))))

    ;; 返回 (values id flags answers)，answers 为 (name type class ttl rdata) 列表。
    (define (decode-response bv)
      (let ((id (bytevector-u16-ref bv 0 'big))
            (flags (bytevector-u16-ref bv 2 'big))
            (qd (bytevector-u16-ref bv 4 'big))
            (an (bytevector-u16-ref bv 6 'big)))
        (let-values (((qname after-q) (parse-name bv 12)))
          (let ((after-question (+ after-q 4)))
            (let loop ((i after-question) (left an) (acc '()))
              (if (<= left 0)
                  (values id flags (reverse acc))
                  (let-values (((rname after-name) (parse-name bv i)))
                    (let* ((rtype (bytevector-u16-ref bv after-name 'big))
                           (rclass (bytevector-u16-ref bv (+ after-name 2) 'big))
                           (ttl (bytevector-u32-ref bv (+ after-name 4) 'big))
                           (rdlen (bytevector-u16-ref bv (+ after-name 8) 'big))
                           (rdata-start (+ after-name 10))
                           (rdata (bytevector-copy bv rdata-start
                                                   (+ rdata-start rdlen))))
                      (loop (+ rdata-start rdlen) (- left 1)
                            (cons (list rname rtype rclass ttl rdata) acc))))))))))))
