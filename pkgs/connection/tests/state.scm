(import (scheme base)
        (npl test)
        (npl string)
        (connection state)
        (xmpp serializer))

(test-begin "connection-state")

;; TC-CONN-013 新连接 await-header
(let ((s (make-session)))
  (test-equal "TC-CONN-013 initial" 'await-header (session-phase s)))

;; TC-CONN-014 合法流头 -> await-auth + features
(let ((s (make-session)))
  (let ((r (session-handle s '(stream:stream (@ (to . "localhost"))))))
    (test-equal "TC-CONN-014 phase" 'await-auth (session-phase s))
    (test-equal "TC-CONN-014 features" 'stream:features (car r))))

;; TC-CONN-015 认证成功 -> await-header（新流）
(let ((s (make-session)))
  (session-handle s '(stream:stream (@ (to . "localhost"))))
  (session-handle s '(auth (@ (mechanism . "PLAIN"))))
  (test-equal "TC-CONN-015 after auth" 'await-header (session-phase s)))

;; TC-CONN-016 bind 成功 -> bound
(let ((s (make-session)))
  (session-phase-set! s 'await-bind)
  (session-handle s '(iq (@ (type . "set")) (bind)))
  (test-equal "TC-CONN-016 bound" 'bound (session-phase s)))

;; TC-CONN-017 await-header 时发 message -> not-authorized
(let ((s (make-session)))
  (let ((r (session-handle s '(message))))
    (let ((out (utf8->string (serialize-stanza r))))
      (test-assert "TC-CONN-017 not-authorized"
                   (string-contains out "not-authorized")))))

;; TC-CONN-018 bound 时发 auth -> 错误但状态不变
(let ((s (make-session)))
  (session-phase-set! s 'bound)
  (session-handle s '(auth))
  (test-equal "TC-CONN-018 still bound" 'bound (session-phase s)))

;; TC-CONN-055 bound 后未知 stanza 返回错误但不断链
(let ((s (make-session)))
  (session-phase-set! s 'bound)
  (let ((r1 (session-handle s '(presence)))
        (r2 (session-handle s '(iq (@ (type . "get") (id . "q1")) (foo))))
        (r3 (session-handle s '(foo))))
    (test-assert "TC-CONN-055 presence service-unavailable"
                 (string-contains (utf8->string (serialize-stanza r1)) "service-unavailable"))
    (test-assert "TC-CONN-055 iq feature-not-implemented"
                 (string-contains (utf8->string (serialize-stanza r2)) "feature-not-implemented"))
    (test-assert "TC-CONN-055 unknown top-level"
                 (string-contains (utf8->string (serialize-stanza r3)) "service-unavailable"))
    (test-equal "TC-CONN-055 still bound" 'bound (session-phase s))))

(test-end "connection-state")
