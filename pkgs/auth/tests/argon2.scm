(import (scheme base)
        (npl test)
        (npl crypto)
        (npl string)
        (auth argon2))

(test-begin "auth-argon2")

;; TC-AUTH-005 Argon2id 向量：与 (npl crypto) 直接调用一致，salt 每次不同，验证均 #t。
(test-assert "TC-AUTH-005 argon2id available" (crypto-argon2id-available?))

(let ((h1 (hash-password "pencil"))
      (h2 (hash-password "pencil")))
  (test-assert "TC-AUTH-005 phc prefix" (string-prefix? "$argon2id$" h1))
  (test-assert "TC-AUTH-005 no plaintext" (not (string-contains h1 "pencil")))
  (test-assert "TC-AUTH-005 salt differs" (not (string=? h1 h2)))
  (test-equal "TC-AUTH-005 verify correct" #t (verify-password "pencil" h1))
  (test-equal "TC-AUTH-005 verify wrong" #f (verify-password "wrong" h1)))

;; 解析 PHC 得到正确参数
(let ((h (hash-password "x")))
  (let ((r (parse-phc h)))
    (test-assert "TC-AUTH-005 parse-phc ok" r)
    (let ((m (list-ref r 0)) (t (list-ref r 1)) (p (list-ref r 2))
          (salt (list-ref r 3)) (hashstr (list-ref r 4)))
      (test-equal "TC-AUTH-005 m" 65536 m)
      (test-equal "TC-AUTH-005 t" 3 t)
      (test-equal "TC-AUTH-005 p" 1 p)
      (test-assert "TC-AUTH-005 salt non-empty" (> (string-length salt) 0))
      (test-assert "TC-AUTH-005 hash non-empty" (> (string-length hashstr) 0)))))

;; 畸形 PHC 返回 #f，不崩溃
(test-equal "TC-AUTH-005 malformed phc" #f (verify-password "x" "not-a-phc"))
(test-end "auth-argon2")
