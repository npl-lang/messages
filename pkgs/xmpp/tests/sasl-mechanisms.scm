(import (scheme base)
        (npl test)
        (npl binary)
        (npl string)
        (xmpp sasl)
        (xmpp serializer))

(test-begin "xmpp-sasl-mechanisms")

;; TC-XMPP-070 优先级顺序
(test-equal "TC-XMPP-070 priority list"
            "SCRAM-SHA-256-PLUS,SCRAM-SHA-1-PLUS,SCRAM-SHA-256,SCRAM-SHA-1,EXTERNAL,PLAIN"
            (apply string-append
                   (let loop ((xs sasl-priority) (acc '()))
                     (if (null? xs) (reverse acc)
                         (loop (cdr xs)
                               (cons (if (null? acc) (car xs)
                                         (string-append "," (car xs)))
                                     acc))))))
(test-equal "TC-XMPP-070 select highest" "SCRAM-SHA-256-PLUS"
            (sasl-select sasl-priority))
(test-equal "TC-XMPP-070 select from comma string" "SCRAM-SHA-256"
            (sasl-select "PLAIN,SCRAM-SHA-256,SCRAM-SHA-1"))
(test-equal "TC-XMPP-070 select unknown" #f (sasl-select "FOO"))

;; TC-XMPP-071 无 CB 能力不广播 -PLUS
(let ((ms (sasl-mechanisms '((tls . #t) (channel-binding . #f)))))
  (test-equal "TC-XMPP-071 no PLUS" #f
              (or (member "SCRAM-SHA-256-PLUS" ms)
                  (member "SCRAM-SHA-1-PLUS" ms)))
  (test-assert "TC-XMPP-071 has SCRAM-SHA-256" (member "SCRAM-SHA-256" ms)))
(let ((xml (utf8->string (serialize-stanza
                           (advertise-sasl '((tls . #t) (channel-binding . #t)))))))
  (test-assert "TC-XMPP-071 PLUS advertised with cb" (string-contains xml "SCRAM-SHA-256-PLUS")))

;; TC-XMPP-072 非 TLS 连接不广播 PLAIN
(let ((ms (sasl-mechanisms '((tls . #f) (allow-plaintext . #t) (xmpp-host . "0.0.0.0")))))
  (test-equal "TC-XMPP-072 no PLAIN" #f (member "PLAIN" ms))
  (test-equal "TC-XMPP-072 plain-allowed? #f" #f
              (plain-allowed? '((tls . #f) (allow-plaintext . #t) (xmpp-host . "0.0.0.0")))))

;; TC-XMPP-073 TLS + 配置开启：PLAIN 排最后
(let* ((ctx '((tls . #t) (allow-plaintext . #t) (channel-binding . #t)))
       (ms (sasl-mechanisms ctx))
       (xml (utf8->string (serialize-stanza (advertise-sasl ctx)))))
  (test-equal "TC-XMPP-073 plain-allowed? #t" #t (plain-allowed? ctx))
  (test-equal "TC-XMPP-073 PLAIN last" "PLAIN" (car (reverse ms)))
  (test-assert "TC-XMPP-073 PLUS before PLAIN"
               (< (let loop ((xs ms) (i 0))
                    (if (equal? (car xs) "SCRAM-SHA-256-PLUS") i (loop (cdr xs) (+ i 1))))
                  (let loop ((xs ms) (i 0))
                    (if (equal? (car xs) "PLAIN") i (loop (cdr xs) (+ i 1)))))))

(test-end "xmpp-sasl-mechanisms")
