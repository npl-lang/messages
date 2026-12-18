(import (scheme base)
        (npl test)
        (messages config))

(test-begin "messages-config")
(let ((c (default-config)))
  (test-equal "default domain" "localhost" (config-domain c))
  (test-equal "default driver" 'sqlite3 (config-driver c))
  (test-equal "default port" 5222 (config-xmpp-port c))
  (test-assert "default config valid" (config-valid? c)))

(let ((c (config-from-alist
           '((domain "example.org")
             (data-dir "/srv/messages")
             (db (driver sqlite3) (dsn "/srv/messages/m.db"))
             (xmpp (port 5223))))))
  (test-equal "parsed domain" "example.org" (config-domain c))
  (test-equal "parsed nested dsn" "/srv/messages/m.db" (config-dsn c))
  (test-equal "parsed nested port" 5223 (config-xmpp-port c)))

(let ((c (load-config #f)))
  (test-equal "load-config with no file" "localhost" (config-domain c)))
(test-end "messages-config")
