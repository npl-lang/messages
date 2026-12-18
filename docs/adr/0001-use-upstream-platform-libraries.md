# ADR-0001: 直接使用上游平台库

- 状态：Accepted（2026-12-18）
- 背景：NPL 0.1.1 已内置本项目所需的平台能力。核实 `~/.npl/dist/current/share/npl/lib/npl/` 后确认：
  `(npl crypto)`、`(npl decimal)`、`(npl money)`、`(npl binary)`、`(npl uuid)`、
  `(npl unicode)`、`(npl idna)`、`(npl precis)`、`(npl data hash-map/hash-set/pvector/typed-vector)`、
  `(npl tls)` 的**服务端配置 + 异步内存 BIO TLS 会话引擎 + 通道绑定导出**、
  `(npl net)` 的 **poll-set / waker 等待原语**、`(npl dbi)` 的结构化 SQLSTATE 错误、
  `(npl json)` 的 JCS / JSON Pointer / exact number 均已存在。
- 决策：
  1. 本仓库直接 import 上述上游库，不重复实现平台能力。
  2. `pkgs/dbi-postgresql` 仍需实现（标准库 dbi 驱动只有 sqlite3），它是本仓库唯一的 L0 native 包。
  3. XMPP 流式 XML、JID 规范化策略等协议层逻辑仍在 `pkgs/xmpp`，只复用上游原语。
- 后果：P0 的平台工作集中在 `storage`/`jobs`/`web` 与应用层；CI 只需固定 libpq 构建依赖。
