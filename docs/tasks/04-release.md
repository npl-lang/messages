# 任务库 · 演示、运维、文档、安全与负载（E2E / OPS / DOC / SEC / PERF）

> 图例与全局 DoD 见 `docs/tasks/README.md`；用例见 `docs/tests/04-e2e-scenarios.md` 与 `docs/tests/05-interop-load-security.md`。

## E2E — 每迭代的退出门禁脚本（永久回归）

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-E2E-001 | I1 | 两人互发消息演示 | `scripts/two-user-demo.sh` + `tests/e2e/two-users.scm`；临时端口/DSN、两客户端、6 个 `SCN-I1-*`、transcript 输出 | T-TEST-003 | TC-E2E-001..015 |
| T-E2E-002 | I2 | TLS + 离线演示 | `scripts/tls-offline-demo.sh`：`openssl s_client -starttls xmpp`、离线→上线补投、杀进程重启补投 | T-CONN-004, T-MSG-004 | TC-E2E-020..029 |
| T-E2E-003 | I3 | 完整 IM 演示 | `scripts/im-demo.sh`：加好友→订阅→presence→消息→回执→更正→MAM 分页 | T-PRES-002, T-MSG-008 | TC-E2E-030..039 |
| T-E2E-004 | I4 | 双后端演示参数化 | 同一演示脚本以 `MESSAGES_DB_DRIVER=postgresql` 再跑一遍 | T-PG-006 | TC-E2E-016, TC-E2E-018 |
| T-E2E-005 | I5 | s2s 互通脚本 | `scripts/interop-s2s.sh`：Prosody/ejabberd 双域互发 | T-TEST-009 | TC-E2E-040..049, TC-X-021..022, TC-X-030 |
| T-E2E-006 | I6 | AP Actor 演示 | `scripts/ap-actor-demo.sh`：WebFinger→Actor→签名 Follow 入站 | T-FED-002 | TC-E2E-050..059 |
| T-E2E-007 | I7 | 桥接演示 | `scripts/bridge-demo.sh`：XMPP 发帖→Mastodon 时间线→远端回复→XMPP | T-BRDG-002 | TC-E2E-060..069, TC-X-034, TC-X-044 |
| T-E2E-008 | I8 | MUC/PubSub 演示 | `scripts/muc-pubsub-demo.sh`：建房间→加入→历史→发布→PEP 通知 | T-MUC-002, T-PSUB-003 | TC-E2E-070..079, TC-X-046..047, TC-X-053..054 |
| T-E2E-009 | I9 | WS/上传演示 | `scripts/ws-upload-demo.sh`：浏览器客户端 WS 登录、槽位上传、分享 URL | T-CONN-012, T-WEB-018 | TC-E2E-080..089, TC-WEB-045, TC-X-059 |
| T-E2E-010 | I10 | 生产检查 | `scripts/production-check.sh`：全量回归 + 备份恢复 + 升级演练 + 健康检查 | T-CI-015 | TC-CI-020, TC-E2E-090..099 |
| T-E2E-011 | I2 | 永久回归参数化 | `two-user-demo.sh` 支持 `--tls`/`--driver`，"alice 与 bob 互发消息"断言永不变（EXECUTION-PLAN §7.3） | T-E2E-001 | TC-E2E-017, TC-E2E-019 |

## OPS — `deploy/`、`docs/ops.md`、运维手册

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-OPS-001 | I10 | systemd 单元 | `deploy/messages.service`：`ExecStart=npl run messages serve`、重启策略、最小权限 | T-ROOT-002 | TC-OPS-001 |
| T-OPS-002 | I10 | docker-compose | `deploy/docker-compose.yml`：服务 + PG + 反向代理 + 证书卷 | T-PG-006 | TC-OPS-002 |
| T-OPS-003 | I10 | 反代配置 | nginx/caddy 示例：TLS 终止、WS 升级路径、安全头 | T-WEB-009 | TC-OPS-003 |
| T-OPS-004 | I10 | ops.md | `docs/ops.md`：部署、配置、监控、告警、常见故障、容量规划 | T-TELE-010 | TC-OPS-004 |
| T-OPS-005 | I10 | 备份手册 | 备份命令、校验和、异地保存、恢复演练步骤 | T-STOR-037 | TC-E2E-091, TC-OPS-005..007 |
| T-OPS-006 | I10 | 升级/回滚手册 | 零停机升级顺序、回滚=备份+旧二进制、版本兼容表 | T-SCHEMA-054 | TC-E2E-093, TC-OPS-008..010 |
| T-OPS-007 | I10 | 证书运维 | 证书申请/热重载/到期告警流程 | T-ENC-003 | TC-OPS-011 |
| T-OPS-008 | I10 | 日志与隐私运维 | 日志轮转、脱敏、保留期、审计查询手册 | T-TELE-009 | TC-OPS-012 |
| T-OPS-009 | I10 | 容量与配额 | 连接数/上传配额/归档保留的推荐值与调参说明 | T-CONN-010, T-WEB-022 | TC-OPS-013 |
| T-OPS-010 | I10 | 故障 runbook | DB 断连、worker 卡死、证书过期、队列积压的处置脚本 | T-CI-016 | TC-OPS-014..016 |
| T-OPS-011 | I10 | 已知限制清单 | `docs/known-limitations.md`：未实现/实验性/与生态差异，公开不静默 | T-DOC-004 | TC-OPS-017 |
| T-OPS-012 | I10 | 部署验收 | 干净机器按 ops.md 从零到 `/readyz` 200 的自动化演练 | T-OPS-004 | TC-E2E-099, TC-OPS-018..020 |

## DOC — 文档账本与协议矩阵

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-DOC-001 | I1 | I1 账本更新 | `IMPLEMENTATION.md` 对应条目 `TESTED` + 实测结果；`protocol-matrix.md` 5 项 `done` + 用例路径；`TRACEABILITY.md` I1 勾选 | T-E2E-001 | TC-DOC-001 |
| T-DOC-002 | I2 | I2 账本更新 | 同上，含 XEP 条目与迁移登记 | T-E2E-002 | TC-DOC-002 |
| T-DOC-003 | I4 | 完成度报告 | `TRACEABILITY.md` 的按迭代/按包/按协议完成度表与自动统计脚本 | T-CI-005 | TC-DOC-003 |
| T-DOC-004 | I10 | 协议矩阵定稿 | `protocol-matrix.md` 全表状态 + 用例路径 + 目标迭代 + 备注 | T-DOC-003 | TC-DOC-004, TC-E2E-098 |
| T-DOC-005 | I10 | ADR 补记 | 新增决策（桥接语义、AP 签名过渡、多节点路由）补 ADR | T-BRDG-002 | TC-DOC-005 |
| T-DOC-006 | I1 | 文档一致性检查 | `scripts/doc-consistency.sh` 并纳入 `scripts/check.sh`：①任务↔用例**双向绑定**（任务的「用例」列必须包含所有指向它且迭代不晚于它的用例）；②ID 唯一且无悬空引用；③用例迭代不早于其关联任务、任务「用例」列无更晚迭代用例；④依赖图无环、无自依赖、无前向（更晚迭代）依赖；⑤计数与 `tasks/README.md`、`tests/README.md` 的表一致；⑥`TRACEABILITY.md` §4 账本逐迭代列全任务与用例；⑦§2 每个协议条目在 `protocol-matrix.md` 有同名行与目标迭代；⑧迁移版本 pin 与迭代末版本表一致；⑨`schema-migrations.md` 与 `pkgs/storage/migrations/` 一致。**I1 即落地**（文档在 I1 前已出现漂移，不能拖到 I10） | T-CI-001 | TC-DOC-006 |
| T-DOC-007 | I10 | 用户与客户端指南 | 支持客户端列表、配置示例、FAQ | T-OPS-004 | TC-DOC-007 |
| T-DOC-008 | I10 | 贡献与发布说明 | CHANGELOG、版本号规则、发布检查单 | T-CI-017 | TC-DOC-008 |
| T-DOC-009 | I10 | AGENTS/PLAN 回写 | 工具链 API 差异、阶段状态、新文档索引回写 | T-DOC-004 | TC-DOC-009 |
| T-DOC-010 | I10 | LICENSE 与致谢 | 依赖与规范引用清单 | — | TC-DOC-010 |

## SEC — 安全用例与防护（`PLAN.md` §8 清单任务化）

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-SEC-001 | I1 | XML 攻击向量 | DTD/ENTITY/注释/PI/深度 33/65 KiB/非法 UTF-8/属性 65 拒绝 | T-XMPP-001 | TC-S-001..008 |
| T-SEC-002 | I4 | 安全用例作业 | 把 `TC-S-*` 组织为可独立触发作业 | T-SEC-001 | TC-S-028 |
| T-SEC-003 | I2 | 认证安全 | 非 TLS SASL 拒绝、重放 nonce/错误 proof、未知用户耗时相近、爆破节流 | T-AUTH-004, T-XMPP-014 | TC-S-009..016 |
| T-SEC-004 | I2 | 传输安全 | TLS 1.2 最低、优先 1.3、证书过期/私钥权限/热重载；**I2 只覆盖 c2s 服务端证书加载与握手策略**，证书主机名匹配（RFC 6125/9525）属 s2s，在 I5 由 `T-ENC-005` 与 TC-ENC-016..020 覆盖 | T-ENC-003 | TC-S-015..017, TC-S-019..022 |
| T-SEC-005 | I5 | s2s 恶意入站 | 伪造 `from`、拨号 key 非法、放大攻击、未认证 stanza | T-CONN-011 | TC-S-029..034 |
| T-SEC-006 | I6 | AP 验签攻击 | 篡改 body、Date 超窗、签名重放、域名不一致、取键 SSRF | T-FED-003 | TC-S-035..039 |
| T-SEC-007 | I6 | SSRF 全集 | 私网/回环/链路本地/IPv6 映射/userinfo/重定向逐跳/超大响应/超时 | T-WEB-003, T-DNS-010 | TC-S-040..048 |
| T-SEC-008 | I9 | 上传安全 | 大小/类型/magic bytes/一次性槽位/过期/配额/路径穿越 | T-WEB-018 | TC-S-049..054 |
| T-SEC-009 | I4 | 慢速攻击 | slowloris、慢速请求体、半开连接清理 | T-CONN-010 | TC-S-023..025, TC-S-027, TC-X-016 |
| T-SEC-010 | I10 | 隐私 | 日志/指标/审计/错误信息中不含正文、口令、token、私钥 | T-TELE-009 | TC-S-055 |
| T-SEC-011 | I10 | 限流与反滥用 | 注册策略、连接/stanza/HTTP 限流、域黑白名单、举报与审核 | T-WEB-002, T-FED-013 | TC-S-056..058 |
| T-SEC-012 | I10 | 全量安全审计 | TLS 扫描、fuzz 报告、依赖与权限复核 | T-SEC-001..011 | TC-S-059..060 |

## PERF — 负载、长稳、故障注入

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-PERF-001 | I4 | 单连接基准 | 单连接 stanza 往返延迟、内存占用上界 | T-TEST-012 | TC-L-001, TC-PERF-001 |
| T-PERF-002 | I4 | 千级并发 | 1000 并发 c2s 连接内存/GC/延迟基准（ADR-0003 首个技术验证点） | T-CONN-010 | TC-CI-013, TC-L-002..004, TC-PERF-002..004 |
| T-PERF-003 | I4 | 消息扇出 | 多资源/多联系人扇出吞吐与背压 | T-MSG-002 | TC-L-005, TC-PERF-005 |
| T-PERF-004 | I4 | AP 投递排队 | 通用作业队列在 1 万条积压下的吞吐与延迟（I4 用 `kind="noop"` 任务压测）；I7 起换 AP 投递负载复跑同一脚本 | T-JOBS-007 | TC-L-006, TC-PERF-006 |
| T-PERF-005 | I4 | 基准回归阈值 | 基准劣化超过 20% 使 CI 失败 | T-CI-010 | TC-L-007, TC-PERF-007, TC-X-015 |
| T-PERF-006 | I10 | 长稳 soak | 7 天连接/消息/投递长稳，内存无泄漏趋势 | T-TEST-012 | TC-E2E-094, TC-L-008..010, TC-PERF-008..010, TC-TELE-021 |
| T-PERF-007 | I10 | 故障注入 | 杀 worker、断 DB、断网、慢响应后的恢复与租约语义 | T-TEST-015 | TC-E2E-095, TC-L-011..014, TC-PERF-011..014 |
| T-PERF-008 | I10 | 多节点压测 | 两节点 PG NOTIFY 路由下的吞吐与一致性 | T-SESS-006 | TC-L-015, TC-PERF-015 |
| T-PERF-009 | I10 | 迁移耗时 | 100 万行基线库上各迁移耗时登记 | T-SCHEMA-055 | TC-L-016, TC-PERF-016 |
| T-PERF-010 | I10 | 容量报告 | `docs/benchmarks/final.md`：延迟分位数、内存、队列深度、已知瓶颈 | T-PERF-006 | TC-L-017, TC-PERF-017..019 |
