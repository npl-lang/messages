(define-library (dbi-postgresql driver)
  ;; (npl dbi) 的 PostgreSQL 驱动。
  ;; 当前构建为可用性桩：加载成功但 open 会给出明确错误；
  ;; 安装 libpq 后由 src/postgres_bridge.c 接入 PQ* API。
  (export postgresql-available? register-postgresql-driver!)
  (import (scheme base)
          (npl native)
          (npl dbi))
  (begin
    (define native-loaded?
      (guard (_ (else #f))
        (load-native-library "dbi_postgresql")
        #t))

    (define (unavailable who)
      (error (string-append who ": 未接入 libpq（请安装 PostgreSQL 客户端开发包）")))

    (define (postgresql-available?)
      (and native-loaded?
           (guard (_ (else #f))
             (= ((native-procedure "npl_pg_available" 1) #f) 1))))

    (define (open-fn dsn . opts) (unavailable "dbi-postgresql open"))
    (define (close-fn conn) (unavailable "dbi-postgresql close"))
    (define (exec-fn conn sql . maybe-params) (unavailable "dbi-postgresql exec"))
    (define (prepare-fn conn sql) (unavailable "dbi-postgresql prepare"))
    (define (finalize-fn stmt) (unavailable "dbi-postgresql finalize"))
    (define (bind-fn stmt params) (unavailable "dbi-postgresql bind"))
    (define (step-fn stmt) (unavailable "dbi-postgresql step"))
    (define (colnames-fn stmt) (unavailable "dbi-postgresql colnames"))
    (define (changes-fn conn) (unavailable "dbi-postgresql changes"))
    (define (lastid-fn conn) (unavailable "dbi-postgresql lastid"))

    (define (register-postgresql-driver!)
      (let ((drv (make-dbi-driver 'postgresql
                                  open-fn close-fn exec-fn prepare-fn
                                  finalize-fn bind-fn step-fn colnames-fn
                                  changes-fn lastid-fn)))
        (dbi-register-driver! drv)
        drv))))
