(import (scheme base)
        (scheme write)
        (npl test)
        (npl string)
        (xmpp xep-iq))

;; T-XEP-001/002/004/005/006 的 IQ 响应回归。
(test-begin "xep-iq")

(define (sxml->string x)
  (let ((p (open-output-string)))
    (write x p)
    (get-output-string p)))

(define (iq type id child)
  (list 'iq (list '@ (list 'type type) (list 'id id)) child))

(test-assert "TC-XEP-001 ping result"
  (let ((r (iq-response (iq "get" "p1" (list 'ping (list '@ (list 'xmlns "urn:xmpp:ping")))))))
    (and r (string-contains (sxml->string r) "p1"))))

(test-assert "TC-XEP-002 disco info features"
  (let ((r (iq-response (iq "get" "d1" (list 'query (list '@ (list 'xmlns "http://jabber.org/protocol/disco#info")))))))
    (and r (string-contains (sxml->string r) "urn:xmpp:ping"))))

(test-assert "TC-XEP-009 version response"
  (let ((r (iq-response (iq "get" "v1" (list 'query (list '@ (list 'xmlns "jabber:iq:version")))))))
    (and r (string-contains (sxml->string r) "npl-messages"))))

(test-assert "TC-XEP-006 last activity seconds=0"
  (let ((r (iq-response (iq "get" "l1" (list 'query (list '@ (list 'xmlns "jabber:iq:last")))))))
    (and r (string-contains (sxml->string r) "seconds"))))

(test-assert "TC-XEP-007 entity time UTC"
  (let ((r (iq-response (iq "get" "t1" (list 'time (list '@ (list 'xmlns "urn:xmpp:time")))))))
    (and r (string-contains (sxml->string r) "tzo"))))

(test-assert "TC-XEP-001 set ping no response" (not (iq-response (iq "set" "p2" (list 'ping)))))

(test-end "xep-iq")
