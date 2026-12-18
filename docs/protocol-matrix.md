# 协议支持矩阵（状态跟踪）

> 状态取值：`planned`（在计划中）、`wip`（实现中）、`done`（已实现并有测试）。
> 每个条目完成时请补上引用测试用例（文件路径或测试名）。

## XMPP 核心与时序（P1）

| 规范 | 状态 | 测试用例 | 备注 |
| --- | --- | --- | --- |
| RFC 6120 流 / stanza / 错误 | planned | — | 流式 XML 解析器在 `pkgs/xmpp` |
| STARTTLS（c2s 5222） | planned | — | 用 `(npl tls)` 服务端配置 + 异步引擎 |
| SASL SCRAM-SHA-256(-PLUS) | planned | — | 用 `(npl crypto)` |
| SASL SCRAM-SHA-1(-PLUS) | planned | — | 兼容 |
| SASL EXTERNAL / PLAIN | planned | — | PLAIN 仅 TLS 下可选 |
| 资源绑定 / stream features | planned | — | |
| RFC 7622 JID / PRECIS | planned | — | `(npl precis)` / `(npl idna)` |
| RFC 6121 roster / presence / 路由 | planned | — | |
| XEP-0198 Stream Management | planned | — | |
| XEP-0313 MAM / XEP-0059 RSM | planned | — | |
| XEP-0280 Carbons | planned | — | |
| XEP-0030 / 0199 / 0092 / 0202 / 0012 | planned | — | |
| XEP-0479 Compliance Suites 2023 核心 | planned | — | P1–P4 公开达标目标 |

## XMPP S2S（P2）

| 规范 | 状态 | 测试用例 | 备注 |
| --- | --- | --- | --- |
| SRV / 直连 TLS 解析 | planned | — | `pkgs/dns` |
| SASL EXTERNAL + Dialback | planned | — | |
| 证书身份校验 RFC 6125/7590 | planned | — | |
| Bidi（XEP-0288） | planned | — | 可选 |

## ActivityPub（P3）

| 端点 / 规范 | 状态 | 测试用例 | 备注 |
| --- | --- | --- | --- |
| WebFinger / NodeInfo | planned | — | |
| Actor / Inbox / Outbox / 集合 | planned | — | |
| draft-cavage HTTP Signatures | planned | — | 后续 RFC 9421 |
| 入站验签流水线 / SSRF 防护 | planned | — | |
| 投递 worker / 重试 / 去重 | planned | — | |
| XMPP↔AP 桥接 | planned | — | 根 `bridge` |

## 高级 IM / 群组（P4）

| XEP | 状态 | 测试用例 | 备注 |
| --- | --- | --- | --- |
| XEP-0045 MUC | planned | — | |
| XEP-0060 PubSub / XEP-0163 PEP | planned | — | |
| XEP-0277 Microblogging | planned | — | |
| XEP-0184/0085/0308/0333/0359/0424/0444/0461 | planned | — | |
| XEP-0363 HTTP Upload | planned | — | P5 复用 `web` |
| XEP-0191 Blocking / XEP-0115 Caps | planned | — | |

## Web / Bot（P5）

| 规范 | 状态 | 测试用例 | 备注 |
| --- | --- | --- | --- |
| RFC 7395 XMPP over WebSocket | planned | — | `web` 连接升级 |
| XEP-0114 外部组件网关 | planned | — | `bot` |
| XEP-0357 Push Notifications | planned | — | |
