(import (scheme base)
        (npl test)
        (npl dbi)
        (npl string)
        (storage db)
        (messaging offline)
        (messaging mam))

;; TC-MSG-020..026 / TC-XEP-032..035 / TC-XEP-029..031 的存储层回归。
(test-begin "messaging-offline")

(let* ((st (open-storage 'sqlite3 ":memory:"))
       (v (migrate! st)))
  (test-equal "TC-MSG-020 schema version" 9 v)
  (store-offline! st "bob@localhost" "alice@localhost/phone"
                  "<message from='alice@localhost/phone' to='bob@localhost' id='o1'><body>offline one</body></message>")
  (store-offline! st "bob@localhost" "alice@localhost/phone"
                  "<message from='alice@localhost/phone' to='bob@localhost' id='o2'><body>offline two</body></message>")
  (test-equal "TC-MSG-020 offline count" 2 (offline-count st "bob@localhost"))
  (archive-message! st "alice@localhost" "bob@localhost" "out"
                    1700000000123
                    "<message id='o1'><body>offline one</body></message>" "o1" "c2s")
  (test-equal "TC-MSG-027 archive count" 1 (length (mam-records st "alice@localhost")))
  (test-equal "TC-XEP-032 peer filter" 0
              (length (mam-records st "alice@localhost" "carol@localhost")))
  (let ((rows (fetch-offline! st "bob@localhost")))
    (test-equal "TC-MSG-021 fetch order" 2 (length rows))
    (test-assert "TC-MSG-021 first stanza" (string-contains (car (car rows)) "offline one"))
    (test-equal "TC-MSG-022 table drained" 0 (offline-count st "bob@localhost")))
  (test-assert "TC-XEP-036 delay stamp UTC"
               (string-suffix? "Z" (delay-stamp 1700000000123)))
  (test-assert "TC-XEP-036 delay inserted"
               (string-contains (with-delay-stamp "<message id='o1'><body>x</body></message>"
                                                 "2023-11-14T22:13:20.123Z")
                                "<delay xmlns='jabber:x:delay'"))
  (test-assert "TC-XEP-032 mam result xml"
               (string-contains (mam-result-xml "q1" "o1" "<message/>" "2023-11-14T22:13:20.123Z")
                                "urn:xmpp:mam:2"))
  (test-assert "TC-XEP-032 mam fin xml"
               (string-contains (mam-fin-xml "q1" 1 #t) "complete='true'"))
  (close-storage st))

(test-end "messaging-offline")
