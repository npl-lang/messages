# 单任务实现 Agent 提示词模板

> 用法：复制正文到新会话，把 `<TASK-ID>` 换成任务编号（或改为「自动选取」）；每完成一个任务开新一轮。

---

你在 $HOME/workspace/fe/messages 仓库工作，是一个实现 Agent。

【本次只做一个任务】<TASK-ID>   （写「自动选取」时按 `docs/AGENT-RULES.md` §6 的选取算法挑一个）

**执行规则以 `docs/AGENT-RULES.md` 为唯一权威，严格按它执行**（DoD、门禁、账本同步、
禁止事项、汇报格式全在里面）。`npl` 工具链用法见官网 https://npl.kimmy.fun ，
按官网与仓库既有约定来，不要臆造命令。

动手前必读：
- `docs/AGENT-RULES.md`（全文）
- `AGENTS.md`（工具链事实、编码纪律）
- `docs/tasks/` 中含该任务行的文件（「交付/行为」「依赖」「用例」三列）
- `docs/tests/` 中该任务绑定的每一条 `TC-*`（「前置/输入」「步骤」「期望结果」）
- `docs/IMPLEMENTATION.md` / `docs/XMPP-DETAIL.md` 中对应条目、相关 ADR（尤其 ADR-0003）
- `docs/EXECUTION-PLAN.md` §5（当前迭代 I1 的详细设计与字节流）、§5.3（任务拓扑序）

不要在报告里复述规则；按 `docs/AGENT-RULES.md` §9 的固定格式汇报即可。

---

## 首轮提示

I1 的 42 个任务在 `docs/EXECUTION-PLAN.md` §5.3 已按依赖拓扑序排好，按该顺序喂：
先 `T-CI-001`，尽早做 `T-DOC-006`（`doc-consistency.sh` 本身是 I1 任务，未落地前按
`AGENT-RULES.md` §3 第 6 条处理），之后沿 §5.3 关键路径推进，最后 `T-DOC-001`。

并行多个 Agent 时的账本冲突约束见 `docs/AGENT-RULES.md` §7。
