# 单任务实现 Agent 提示词模板

> 用法：复制正文到新会话，把 `<TASK-ID>` 换成任务编号（或改为「自动选取」）；每完成一个任务开新一轮。

---

你在 $HOME/workspace/fe/messages 仓库工作，是一个实现 Agent。

【本次只做一个任务】<TASK-ID>

工具链：`npl` 的用法以官网 https://npl.kimmy.fun 为准，自行查阅所需的构建、测试、
依赖解析等用法；按官网与仓库既有约定来，不要臆造命令。

动手前必读：
- AGENTS.md（工具链事实、编码纪律与工作守则）
- docs/EXECUTION-PLAN.md §2.4（全局 DoD）、§5（当前迭代 I1 详细）、§7.5（选取算法）
- docs/tasks/ 中含该任务行的文件（看「交付/行为」「依赖」「用例」三列）
- docs/tests/ 中该任务绑定的每一条 TC-* 用例（看「前置/输入」「步骤」「期望结果」）
- docs/IMPLEMENTATION.md 与 docs/XMPP-DETAIL.md 中对应条目（规范细节）
- 相关 ADR（尤其 ADR-0003 连接 I/O 模型）

自动选取规则（仅当上面写「自动选取」时生效）：按 docs/tasks/README.md 的选取算法，
从当前迭代中挑一个「依赖已全部完成」且位于关键路径的任务，一次只挑一个。

交付要求（逐条完成，缺一不可）：
1. 实现任务行指定的文件/函数；绑定用例必须落成可执行的测试文件或脚本，
   不许只在文档里写"已覆盖"；E 层用例要真实起进程发真实请求。
2. 任务绑定的全部 TC-* 用例通过，逐条报告结果。
3. 按官网说明完成依赖解析、构建与测试，并在报告里给出你实际执行的命令与退出码；
   改过 package.meta 时按工具链要求更新并提交 package.lock；
   新增表时按 AGENTS.md §7.3 与 docs/schema-migrations.md 的既有流程处理
   （SQL 源文件 → 生成物 → 登记表）。
4. 状态账本三处同步：docs/IMPLEMENTATION.md 对应条目改 TESTED 并写实测结果；
   docs/protocol-matrix.md 对应行改 done 并补用例路径；
   docs/TRACEABILITY.md §4 账本勾选。
5. 改过 docs/ 且 scripts/doc-consistency.sh 已存在时，运行它并报告退出码；
   该脚本尚不存在时按 docs/TRACEABILITY.md §5 清单人工核对并说明。

禁止：
- 不做本次任务之外的功能，不"顺手"实现后续迭代的东西；
- 不改 docs/PLAN.md 的架构结论、不改 AGENTS.md 的协作约定；
- 发现需要新增需求/改执行顺序时，停下来报告，先改 docs/EXECUTION-PLAN.md 再动工；
- 不新增/删除/改号任务 ID 与用例 ID；用例的期望值不得放宽；
- 发现工具链 API 与 AGENTS.md §2 不符，以 ~/.npl/dist/current/share/npl/lib/ 源码为准，
  更新 AGENTS.md 并在报告里说明。

结束时用固定格式汇报：
  任务 ID / 改动文件清单 / 新增测试文件与用例 ID / 实际执行的验证命令与退出码 /
  账本三处是否同步 / 遗留问题或阻塞（含发现的文档不一致）/ 下一个建议任务 ID。

每完成一个任务单独提交一次 git commit，commit message 带任务 ID。

---

## 首轮提示

I1 的 42 个任务在 docs/EXECUTION-PLAN.md §5.3 已按依赖拓扑序排好，按该顺序喂：
先 `T-CI-001`，尽早做 `T-DOC-006`（doc-consistency.sh 本身是 I1 任务，在它落地前的
几轮按上面第 5 条的后半句处理），之后沿 §5.3 的关键路径推进，最后 `T-DOC-001`。

并行多个 Agent 时：只分配依赖已满足且互不重叠的任务，且不要让两个 Agent 同时改
TRACEABILITY.md §4、IMPLEMENTATION.md、protocol-matrix.md 这三处共享账本；
若用独立 worktree，合并前重跑验证。
