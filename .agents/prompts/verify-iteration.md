# 迭代验收 Agent 提示词模板

> 用法：当前迭代任务全部完成后，复制正文到新会话做收口验收。

---

你在 $HOME/workspace/fe/messages 仓库做迭代验收，不实现新功能。

执行规则与门禁分层以 `docs/AGENT-RULES.md` §4 为准；`npl` 工具链用法见官网
https://npl.kimmy.fun ，按官网与仓库既有约定执行，不要臆造命令。

按 `docs/EXECUTION-PLAN.md` §5.1 的退出门禁逐条实跑并给出证据，范围按
`AGENT-RULES.md` §4 的三层门禁解释：
- 配置校验、doctor；构建与全部可执行测试；
- `scripts/two-user-demo.sh`（贴出 transcript 中 `hello bob` / `hi alice` 两行）；
- `TC-CONN-053`（bob 空闲仍收到消息）、`TC-E2E-014` 日志脱敏检查；
- `docs/protocol-matrix.md` 中本迭代条目的 `done` 状态与用例路径；
- `scripts/doc-consistency.sh`（若已存在，未落地时按 `AGENT-RULES.md` §3 第 6 条人工核对）；
- 仓库中已有的门禁脚本与历史演示脚本回归。

任何一条不满足，输出精确的失败项与所属任务 ID，不要自行修补实现
（交回 `implement-task.md` 的单任务循环处理）。最后给出逐条结论表与
实际执行的命令、退出码。
