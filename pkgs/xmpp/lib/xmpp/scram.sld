(define-library (xmpp scram)
  ;; SCRAM-SHA-256 / SHA-1 / -PLUS（T-XMPP-014 / RFC 5802 / RFC 7677）：
  ;; client-first / server-first / client-final / server-final / verify-stored-key
  ;; 与有状态服务端步骤机（含 nonce 重放检测与通道绑定校验）。
  (export scram-username-escape scram-username-unescape
          scram-client-first scram-server-first scram-client-final
          scram-server-final verify-stored-key
          scram-hash-of scram-server-step make-scram-server
          scram-first-bare scram-parse-first scram-client-proof
          cbind-expr cbind-gs2)
  (import (scheme base)
          (scheme cxr)
          (npl crypto)
          (npl binary)
          (npl string))
  (begin
    (define (scram-hash-of mechanism)
      (cond ((or (equal? mechanism "SCRAM-SHA-256") (eq? mechanism 'sha256)) 'sha256)
            ((or (equal? mechanism "SCRAM-SHA-1") (eq? mechanism 'sha1)) 'sha1)
            ((and (string? mechanism) (string-suffix? "-PLUS" mechanism))
             (scram-hash-of (substring mechanism 0 (- (string-length mechanism) 5))))
            (else #f)))

    (define (mech-hash-len alg) (if (eq? alg 'sha1) 20 32))

    ;; ---- 用户名转义（RFC 5802 §5.1）----
    (define (scram-username-escape s)
      (let ((n (string-length s)))
        (let loop ((i 0) (acc '()))
          (if (>= i n)
              (apply string-append (reverse acc))
              (let ((c (string-ref s i)))
                (loop (+ i 1)
                      (cons (cond ((char=? c #\=) "=3D")
                                  ((char=? c #\,) "=2C")
                                  (else (string c)))
                            acc)))))))

    (define (scram-username-unescape s)
      (let ((n (string-length s)))
        (let loop ((i 0) (acc '()))
          (cond ((>= i n) (apply string-append (reverse acc)))
                ((char=? (string-ref s i) #\=)
                 (when (> (+ i 2) n) (error "invalid SCRAM username escape" s))
                 (let ((code (substring s (+ i 1) (+ i 3))))
                   (cond ((string=? code "2C") (loop (+ i 3) (cons "," acc)))
                         ((string=? code "3D") (loop (+ i 3) (cons "=" acc)))
                         (else (error "invalid SCRAM username escape" code)))))
                (else (loop (+ i 1) (cons (string (string-ref s i)) acc)))))))

    ;; ---- 通用字符串/字节工具 ----
    (define (substr-index hay needle)
      (let ((n (string-length needle)) (len (string-length hay)))
        (let loop ((i 0))
          (cond ((> i (- len n)) #f)
                ((string=? (substring hay i (+ i n)) needle) i)
                (else (loop (+ i 1)))))))

    (define (split-comma s)
      (let ((n (string-length s)))
        (let loop ((i 0) (start 0) (acc '()))
          (cond ((= i n) (reverse (cons (substring s start n) acc)))
                ((char=? (string-ref s i) #\,)
                 (loop (+ i 1) (+ i 1) (cons (substring s start i) acc)))
                (else (loop (+ i 1) start acc))))))

    (define (scram-client-proof client-final-message)
      (kv-ref (parse-kv client-final-message) "p"))

    (define (parse-kv s)
      (let loop ((parts (split-comma s)) (acc '()))
        (if (null? parts)
            (reverse acc)
            (let* ((p (car parts))
                   (idx (substr-index p "=")))
              (if idx
                  (loop (cdr parts)
                        (cons (cons (substring p 0 idx)
                                    (substring p (+ idx 1) (string-length p)))
                              acc))
                  (loop (cdr parts) acc))))))

    (define (kv-ref alist k)
      (let ((p (assoc k alist))) (and p (cdr p))))

    (define (as-bv x)
      (cond ((bytevector? x) x)
            ((string? x) (base64-decode x))
            (else (error "expected bytevector or base64 string" x))))

    (define (xor-bv a b)
      (unless (= (bytevector-length a) (bytevector-length b))
        (error "proof length mismatch"))
      (bytevector-xor a b))

    ;; cbind 可为 bytevector（默认 tls-server-end-point）或 (type . bytevector)，
    ;; type ∈ {tls-server-end-point, tls-exporter}（RFC 5929 / RFC 9266）。
    (define (cbind-type cbind)
      (cond ((pair? cbind) (car cbind))
            ((bytevector? cbind) 'tls-server-end-point)
            (else #f)))

    (define (cbind-bytes cbind)
      (if (pair? cbind) (cdr cbind) cbind))

    (define (cbind-gs2 cbind)
      (case (cbind-type cbind)
        ((tls-exporter) "p=tls-exporter,,")
        (else "p=tls-server-end-point,,")))

    (define (cbind-data cbind)
      (case (cbind-type cbind)
        ((tls-exporter)
         (string-append "tls-exporter=" (base64-encode (cbind-bytes cbind))))
        (else
         (string-append "ssl-server-end-point="
                        (base64-encode (cbind-bytes cbind))))))

    (define (cbind-expr cbind)
      (string-append (cbind-gs2 cbind) (cbind-data cbind)))

    ;; ---- client-first ----
    ;; 返回 (values client-first-message-bare client-first-message)
    (define (scram-client-first user nonce . maybe-gs2)
      (let ((gs2 (if (null? maybe-gs2) "n,," (car maybe-gs2)))
            (bare (string-append "n=" (scram-username-escape user)
                                 ",r=" nonce)))
        (values bare (string-append gs2 bare))))

    ;; gs2-header = gs2-cbind-flag "," authzid ","；定位第二个逗号的末尾。
    (define (gs2-header-end client-first-message)
      (let ((p1 (substr-index client-first-message ",")))
        (and p1
             (let ((p2 (substr-index (substring client-first-message
                                                (+ p1 1) (string-length client-first-message))
                                     ",")))
               (and p2 (+ p1 p2 2))))))

    (define (scram-first-bare client-first-message)
      (let ((p (gs2-header-end client-first-message)))
        (and p (substring client-first-message p
                          (string-length client-first-message)))))

    (define (scram-parse-first client-first-message)
      (let* ((end (gs2-header-end client-first-message))
             (gs2 (and end (substring client-first-message 0 end)))
             (bare (scram-first-bare client-first-message))
             (kv (and bare (parse-kv bare))))
        (and gs2 bare
             (list (cons 'gs2 gs2)
                   (cons 'user (scram-username-unescape (or (kv-ref kv "n") "")))
                   (cons 'nonce (kv-ref kv "r"))))))

    ;; ---- server-first ----
    ;; stored: (salt iterations stored-key server-key) 或 row-alist；
    ;; 返回 (values server-first-message combined-nonce)
    (define (scram-server-first stored combined-nonce salt iterations . maybe-gs2)
      (let ((msg (string-append "r=" combined-nonce
                                ",s=" (if (string? salt) salt (base64-encode salt))
                                ",i=" (number->string iterations))))
        (values msg combined-nonce)))

    ;; 辅助：从 server-first 取 combined nonce
    (define (server-first-nonce server-first)
      (kv-ref (parse-kv server-first) "r"))

    ;; ---- AuthMessage & client-final ----
    (define (auth-message client-first-bare server-first client-final-wo)
      (string-append client-first-bare "," server-first "," client-final-wo))

    ;; scram-client-final : algorithm password salt iterations
    ;;                      client-first-bare server-first cbind-bv
    ;;                   -> (values client-final-without-proof client-final-message
    ;;                              expected-server-signature)
    (define (scram-client-final algorithm password salt iterations
                                client-first-bare server-first cbind-bv)
      (let* ((alg (if (symbol? algorithm) algorithm (scram-hash-of algorithm)))
             (salt-bv (as-bv salt))
             (salted (crypto-pbkdf2-hmac alg password salt-bv iterations
                                         (mech-hash-len alg)))
             (client-key (crypto-hmac alg salted (string->utf8 "Client Key")))
             (stored-key (crypto-digest alg client-key))
             (server-key (crypto-hmac alg salted (string->utf8 "Server Key")))
             (cbind-attr (string-append "c="
                           (base64-encode
                             (string->utf8
                               (if cbind-bv
                                   (cbind-expr cbind-bv)
                                   "n,,")))))
             (nonce (or (server-first-nonce server-first)
                        (error "missing nonce in server-first")))
             (final-wo (string-append cbind-attr ",r=" nonce))
             (am (auth-message client-first-bare server-first final-wo))
             (client-sig (crypto-hmac alg stored-key (string->utf8 am)))
             (proof (xor-bv client-key client-sig))
             (server-sig (crypto-hmac alg server-key (string->utf8 am))))
        (values final-wo
                (string-append final-wo ",p=" (base64-encode proof))
                server-sig)))

    ;; ---- verify-stored-key ----
    ;; stored-key: base64 字符串或 bytevector；proof: base64 字符串或 bytevector；
    ;; auth-message: 字符串。错误 proof 返回 #f。
    (define (verify-stored-key stored-key proof auth-message algorithm)
      (let* ((alg (if (symbol? algorithm) algorithm (scram-hash-of algorithm)))
             (sk (as-bv stored-key))
             (client-proof (as-bv proof))
             (client-sig (crypto-hmac alg sk (string->utf8 auth-message))))
        (if (not (= (bytevector-length client-proof) (bytevector-length client-sig)))
            #f
            (let ((client-key (xor-bv client-proof client-sig)))
              (crypto-constant-time=? sk (crypto-digest alg client-key))))))

    ;; ---- server-final ----
    ;; 返回 "v=<base64(ServerSignature)>"
    (define (scram-server-final server-key auth-message algorithm)
      (let* ((alg (if (symbol? algorithm) algorithm (scram-hash-of algorithm)))
             (sig (crypto-hmac alg (as-bv server-key)
                               (string->utf8 auth-message))))
        (string-append "v=" (base64-encode sig))))

    (define (gs2-ok? gs2 cbind-bv plus?)
      (cond ((not gs2) #f)
            ((and plus? cbind-bv)
             (string=? gs2 (cbind-gs2 cbind-bv)))
            ((and plus? (not cbind-bv))
             (string=? gs2 "y,,"))
            ((not plus?)
             (or (string=? gs2 "n,,") (string=? gs2 "y,,")))
            (else #f)))

    ;; ---- 有状态服务端步骤机（供 c2s 接线）----
    (define-record-type <scram-server>
      (%make-scram-server algorithm stored-key server-key salt iterations
                          server-nonce cbind-bv seen-nonces state)
      scram-server?
      (algorithm scram-server-algorithm)
      (stored-key scram-server-stored-key)
      (server-key scram-server-server-key)
      (salt scram-server-salt)
      (iterations scram-server-iterations)
      (server-nonce scram-server-nonce)
      (cbind-bv scram-server-cbind-bv)
      (seen-nonces scram-server-seen-nonces scram-server-seen-nonces-set!)
      (state scram-server-state scram-server-state-set!))

    (define (make-scram-server algorithm stored-key server-key salt iterations
                               server-nonce . maybe-cbind)
      (%make-scram-server algorithm stored-key server-key salt iterations
                          server-nonce (if (null? maybe-cbind) #f (car maybe-cbind))
                          '() 'first))

    (define (scram-failure reason)
      (list 'failure (list (string->symbol reason))))

    (define (scram-challenge msg)
      (list 'challenge (list '@ (list 'xmlns "urn:ietf:params:xml:ns:xmpp-sasl"))
            (base64-encode (string->utf8 msg))))

    (define (scram-success verifier)
      (list 'success (list '@ (list 'xmlns "urn:ietf:params:xml:ns:xmpp-sasl"))
            (base64-encode (string->utf8 verifier))))

    ;; scram-server-step : server base64-data -> (values status response-SXML)
    (define (scram-server-step srv data)
      (let* ((decoded (guard (e (else #f))
                        (utf8->string (base64-decode data))))
             (parsed (and decoded (scram-parse-first decoded)))
             (seen (scram-server-seen-nonces srv)))
        (if (not decoded)
            (values 'failure (scram-failure "not-authorized"))
            (cond
            ((eq? (scram-server-state srv) 'first)
             (let ()
               (if (or (not parsed)
                       (not (kv-ref parsed 'nonce))
                       (not (gs2-ok? (kv-ref parsed 'gs2)
                                     (scram-server-cbind-bv srv)
                                     (string-suffix? "-PLUS" (scram-server-algorithm srv)))))
                   (values 'failure (scram-failure "not-authorized"))
                   (let* ((client-nonce (kv-ref parsed 'nonce))
                          (combined (string-append client-nonce
                                                   (scram-server-nonce srv))))
                     (when (member combined (scram-server-seen-nonces srv))
                       (error "nonce-replay" combined))
                     (scram-server-seen-nonces-set! srv
                       (cons combined (scram-server-seen-nonces srv)))
                     (let-values (((sf _c) (scram-server-first
                                             #f combined (scram-server-salt srv)
                                             (scram-server-iterations srv))))
                       (scram-server-state-set! srv
                         (list 'final (scram-first-bare decoded) sf))
                       (values 'challenge (scram-challenge sf)))))))
            ((eq? (car (scram-server-state srv)) 'final)
             (let* ((state (scram-server-state srv))
                    (bare (cadr state))
                    (sf (caddr state))
                    (kv (parse-kv decoded))
                    (cb (kv-ref kv "c"))
                    (nonce (kv-ref kv "r"))
                    (proof (kv-ref kv "p"))
                    (cbind-expected (scram-server-cbind-bv srv))
                    (cb-plain (and cb (utf8->string (base64-decode cb))))
                    (cb-ok (if cbind-expected
                               (and cb-plain
                                    (crypto-constant-time=?
                                      (string->utf8 cb-plain)
                                      (string->utf8 (cbind-expr cbind-expected))))
                               (and cb-plain
                                    (or (string=? cb-plain "n,,")
                                        (string=? cb-plain "y,,")))))
                    (p-pos (substr-index decoded ",p="))
                    (final-wo (and p-pos (substring decoded 0 p-pos))))
               (if (or (not cb-ok) (not nonce) (not proof) (not final-wo)
                       (not (string=? nonce (server-first-nonce sf))))
                   (values 'failure (scram-failure "not-authorized"))
                   (let ((am (auth-message bare sf final-wo)))
                     (if (verify-stored-key (scram-server-stored-key srv)
                                            proof am
                                            (scram-server-algorithm srv))
                         (let ((v (scram-server-final
                                    (scram-server-server-key srv) am
                                    (scram-server-algorithm srv))))
                           (scram-server-state-set! srv 'done)
                           (values 'success (scram-success v)))
                         (values 'failure (scram-failure "not-authorized")))))))
            (else
             (when (and parsed
                        (member (string-append (kv-ref parsed 'nonce)
                                               (scram-server-nonce srv))
                                seen))
               (error "nonce-replay" (kv-ref parsed 'nonce)))
             (values 'failure (scram-failure "not-authorized")))))))))
