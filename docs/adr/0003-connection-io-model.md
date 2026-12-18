# ADR-0003: 每连接单所有者虚拟线程 + poll-set/waker + 异步 TLS 引擎

- 状态：Accepted（2026-12-18）
- 背景：XMPP 是永不结束的全双工 XML 流；`(npl tls)` 的同步外观会让读写线程争用 TLS 状态，
  造成队头阻塞。上游已提供异步内存 BIO 引擎与等待原语。
- 决策：
  1. 每个 c2s/s2s 连接由一个所有者虚拟线程独占其 TLS 会话（`tls-session-*`）与 XML 解析器状态。
  2. 事件循环用 `(npl net)` 的 `make-poll-set` / `make-waker` 同时等待
     “socket 可读” 或 “出站队列有数据（唤醒）” 或定时器。
  3. 其它模块不直接写 socket，只向**有界**出站队列投递消息；队列满按背压策略处理。
  4. 阻塞调用（DBI、DNS、Argon2id、RSA 签名、媒体处理）经 `virtual-thread-block!` 卸载；
     SHA-256/HMAC 等微秒级操作内联。
  5. 共享状态按线程归属或分片锁保护；跨模块副作用走 after-commit hook + `jobs`。
- 后果：P1 的连接层直接基于上游 `(npl tls)` 异步引擎实现，不再自建 `tls-server` 包；
  首个技术验证点是千级并发连接的内存/GC 基准（P1 末）。
