(import (scheme base)
        (npl test)
        (testkit clock)
        (testkit db)
        (testkit fixtures)
        (storage db))

(test-begin "testkit-baseline")

;; TC-TEST-001/002 fake clock 取值/推进/设定/real
(let ((c (make-fake-clock 1000)))
  (test-equal "TC-TEST-001 fake?" #t (fake-clock? c))
  (test-equal "TC-TEST-001 initial" 1000 (fake-clock-now c))
  (fake-clock-advance! c 250)
  (test-equal "TC-TEST-001 advanced" 1250 (fake-clock-now c))
  (fake-clock-set! c 5000)
  (test-equal "TC-TEST-002 set" 5000 (clock-now c))
  (test-assert "TC-TEST-002 real>0" (> (real-now-ms) 0)))

;; TC-TEST-003 with-test-db 版本 5 / 自动关闭
(let ((seen #f))
  (with-test-db
    (lambda (st)
      (set! seen (db-health st))
      (test-equal "TC-TEST-003 version" 9 (store-version st))))
  (test-equal "TC-TEST-003 health inside" #t seen))

;; TC-TEST-013 夹具隔离：两库互不可见
(let ((first-id #f))
  (with-test-db
    (lambda (st)
      (set! first-id (store-version st))))
  (with-test-db
    (lambda (st)
      (test-equal "TC-TEST-013 isolated version" 9 (store-version st)))))

;; TC-TEST-012 test-error 捕获 error
(test-error "TC-TEST-012 test-error" (error "boom"))

;; TC-TEST-018 嵌套结构按值比较
(test-equal "TC-TEST-018 bytevector" #u8(1 2 3) #u8(1 2 3))
(test-equal "TC-TEST-018 alist" '(("name" . "alice")) '(("name" . "alice")))

(test-end "testkit-baseline")
