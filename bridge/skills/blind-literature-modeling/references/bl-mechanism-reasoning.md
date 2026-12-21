# B3.5 历史协议的机制推导（0.20 与 0.21）

0.22.0 使用 `references/bl-foundations.md`，本文件仅为其提供 targets、scales、balances、red_team 等字段的参考。候选数量和选模规则只用于旧任务。

本文件是 `blind-literature-modeling` 的按需参考：**读完参考文献、写第一份 spec 之前**，以及每次改变模型族、状态变量或关键闭合关系之前加载。

它解决的不是“本专业懂多少”，而是把通用的理论建模动作变成可审计产物：

> 先界定系统与必须解释的现象 → 找守恒/平衡/约束 → 比较时间与空间尺度 → 决定谁是状态、谁是代数量或输出 → 为通量/关系选择有依据的闭合 → 写出 ≥2 个可区分的候选机制 → 用极限、量级、反例与红队审查淘汰或修订 → 才写方程。

`bma_blind_check action:"derivation"` 把档案写到 `blind/derivation.json`（协议/报告读取）并渲染 `blind/mechanism_derivation.md`（人读/嵌入报告）。**工具只检查字段完整、数量和一致性；它不能判断物理是否选对。** 通过 BL-7 不等于模型正确，真正的淘汰发生在 B4/B5 的仿真反驳、证据核对与大自检里。

## 0. 何时提交、何时修订

- 旧协议（0.20 或 0.21）在 B3 读完当前清单后、写模型前提交 `derivation_json`。
- 未提交：首轮 `action:"round"`、`action:"freeze"` 被 `BMA_DERIVATION_MISSING` 拒绝；`status` 的 `can_stop=false` 且原因含“机制推导”。
- 每轮大自检的 `checks` 必须包含 `name:"mechanism_audit"`（大小写不敏感）：用本轮数值/证据判断结构是维持、修订还是被推翻。未提供被 `BMA_MECHANISM_AUDIT_MISSING` 拒绝。
- 发现新文献、关键仿真失败、参数矛盾、大自检改变结构、或红队提出致命质疑后，**重新提交**同 schema 的更新档案。`revision` 自动递增，旧版归档到 `blind/derivations/derivation_rev<N>.json|.md`。提交新修订会使旧 freeze 失效，须重新验证并 freeze。
- 摘要/参考文献没有给出的数值或形式：写 `unknown`/`assumed` 及判别依据，不能编造。

## 1. 工作顺序（在纸上完成，不要先写方程再补理由）

1. **系统边界与外部驱动**：哪些在系统内、哪些是规定输入；尺度是分子/细胞/组织/个体/群体；观测窗口多长；外部条件怎样变。边界决定哪些量守恒、哪些必须显式输入。
2. **必须解释/预测的观测目标**：先列 ≥2 条可判定目标（方向、量级、剂量响应、时间过程、空间图样、比较）。分清摘要问题、文献实验证据、仅作背景；不能自己换成更好做的目标。
3. **守恒、收支平衡与硬约束**：列出物质/能量/电荷/个体数/概率质量等总量，或快平衡、热力学、电化学、几何、统计约束。写成“累积 = 输入 − 输出 + 生成 − 消耗”或等价约束；说明因此消去哪些变量、保留哪些状态。
4. **尺度比较**：对关键过程估计或明确标注未知的速率、时间常数、扩散长度、结合/解离、周转、采样间隔等；比较而非只罗列。决定：动态积分、准稳态、快平衡、平均、集总、保留空间、忽略。写清该选择如何改变状态数和方程。
5. **变量审计**：每个变量给单位、角色（state/algebraic/latent/driver/predictor/output）和“为什么必须是这个角色”。不能说明独立收支/时间尺度的量降为代数或输出；不能从示例/摘要抄变量清单。
6. **通量或关系的闭合**：每条过程规律说明形式/方向、依据类别与选择理由，如守恒、质量作用、平衡结合、饱和动力学、协同/阈值、热力学势、输运/扩散、电生理、群平衡、随机倾向、统计关系、现象学近似。**Hill/Michaelis–Menten/幂律等不是默认选择；先问它对应什么极限、机制或数据范围。** 纯现象学关系必须标明外推边界。
7. **≥2 个真正不同的候选机制**：差异至少落在模型族、状态/守恒池、因果路径、闭合关系或至少一个可观测假定之一；同一公式换参数或代数改写不算。若现有证据只支持一个，写一个更简单/替代/竞争解释并给排除它的观测。每个候选都要有可证伪预测、假设、主要风险。
8. **选择与红队**：说明目前保留哪个、为什么（简约性、证据、尺度匹配、可证伪性），以及什么数据会改变选择。主动尝试推翻：删变量会怎样？还有别的守恒/机制吗？闭合是否由量纲/极限/快慢比较支持？参数可辨识吗？哪些结论只在某范围成立？
   - 至少 3 条红队记录、至少覆盖 2 类目标、且至少有 1 条结构问题（boundary/variable/scale/law/model_class），不能只问参数。
   - `outcome=revised` 必须写 `change`；`accepted_limitation` 应进入报告的局限和自检；被否定的候选保留在档案中。
   - 红队写成“真的改了什么/为什么没改”，不是“已验证自洽”一句话。

## 2. 档案 schema：`bma.mechanismDerivation.v1`

所有文本可中文；单位用规范符号；无量纲写 `1`。长度是**最低值**，不是建议字数。

| 顶层 | 要求 |
|---|---|
| `schema` | `"bma.mechanismDerivation.v1"` |
| `boundary` | ≥30 字符：系统边界、内外、尺度/观测窗口 |
| `targets` | ≥2：`{id, kind: qualitative\|quantitative\|dose_response\|dynamics\|comparison\|other, statement, source, why}`；`source` 写摘要/R编号/原理名，不能假称已读正文 |
| `scales` | ≥2：`{id, process, dimension: time\|space\|other, magnitude, unit, choice: dynamic_state\|quasi_steady_state\|fast_equilibrium\|average\|lump\|resolve_spatially\|neglect\|other, consequence, basis}` |
| `balances` | ≥1：`{id, quantity, unit, kind: conservation\|balance\|equilibrium\|thermodynamic\|constraint, statement, consequence, basis}` |
| `candidates` | ≥2：见下；`id` 唯一，`selection.chosen` 必须匹配其中一个 |
| `selection` | `{chosen, rationale≥30, what_would_change≥15}` |
| `red_team` | ≥3、id 唯一，至少 2 类目标且含 ≥1 个结构目标；`{id, target: boundary\|variable\|scale\|law\|model_class\|parameter\|identifiability, challenge, response, outcome: kept\|revised\|accepted_limitation\|rejected_candidate, change?}`；`revised` 的 `change` ≥8 字符 |

每个候选 `candidates[i]`：

- `id`、`name`、`model_class: ode|dae|dde|pde|stochastic|discrete|agent_based|statistical|hybrid|other`
- `variables` ≥1：`{name, unit, role: state|algebraic|latent|driver|predictor|output|other, why≥8}`。ODE/DAE 的 state 必须有收支；DDE 的时滞状态/历史属于边界；PDE 的场变量亦可用此项，role 仍写 state/latent 等。
- `process_laws` ≥1：`{name, form, basis: conservation|balance|equilibrium|mass_action|saturation|cooperativity|thermodynamics|transport|electrophysiology|population|stochastic|statistical|phenomenological|other, rationale≥12}`。`form` 可写公式、比例/方向、或算法/转移核；随机/统计候选也可把倾向函数、概率/观测模型写在这里。
- `predictions` ≥1：`{if_true, if_false, test}`；分别写可观察预测、什么结果反驳、用什么扰动/观测区分。三者都不能空泛。
- `assumptions` ≥1 条非空；`risk` ≥8 字符，写最可能失败之处或最弱环节。

可直接以 `spec/examples/mechanism_derivation.json` 为语法样例；**它只是结构示例，字段内容不可照搬到别的问题。**

调用：

```json
bma_blind_check({
  "run_dir": "<run_dir>",
  "action": "derivation",
  "derivation_json": { "schema": "bma.mechanismDerivation.v1", "boundary": "…", "targets": ["…"], "...": "…" }
})
```

工具返回 `revision`、`sha256`、统计和选中候选；`status` 会显示 `BL-7 derivation: valid rev N`。若报 `BMA_DERIVATION_INVALID`，按 errors 逐条补；不要重试同一不完整对象。

## 3. 让推导适配不同模型族

| 模型族 | 这里的“状态/通量/约束”怎么填 |
|---|---|
| ODE/DAE | 状态是慢储存/调控变量；代数变量由守恒/快平衡消去；对每个状态写生成−消耗。DAE 另写代数约束及一致性条件。 |
| DDE/时滞 | 先解释时滞来源和量级（运输、成熟、反馈）；区分纯死时间、离散多阶段、连续一阶滞后；状态含延迟反馈/历史函数，不把 `delay()` 当作文本装饰。 |
| PDE/空间 | 写连续性/反应−扩散收支、边界与初始条件；用扩散长度/ Peclet/ Thiele/Damköhler 等比较；均匀性是否有数据支持？不得为方便擅自降维。 |
| 随机/群体 | 写概率质量或个体数守恒、出生/死亡/迁移/反应倾向、事件次序与取样；区分内在噪声与参数异质性，写平均场近似的条件。 |
| 离散/个体/网络 | 写状态转移、接触/耦合拓扑、同步/更新规则与不变量；说明连续近似为何适用/不适用。 |
| 统计/现象学 | 写响应变量、预测变量、分布/链接/相关结构及可交换性/独立性假设；限定适用域和外推边界，不包装成机制。 |

对未知领域，可先用 `bma_kb_search` 查相关 archetype/第一性原理，但知识库只是提问清单，不是事实来源；参数和机制仍要来自摘要/参考文献或显式 assumed。

## 4. 从档案到 B4 spec（不要丢掉推理）

- `variables[].role=state` 才对应微分状态（或随机/离散过程的相应状态）；algebraic/driver/output 不应无理由塞进微分方程。PDE/离散/统计的映射按所选模型族和 `bio-modeling-workflow/references/model-spec-kinds.md`。
- `process_laws[].form` 翻译为白名单速率/表达式；`parameter` 的来源在 spec 中逐项写 measured/estimated/assumed/fitted，quote 逐字来自可读参考文献；档案里的依据不能代替 quote 核验。
- `predictions` 作为仿真场景、剂量响应、扰动或大自检 `mechanism_audit` 的判据。若模型无法实现某个预测，回到候选/尺度/闭合重推，而不是只改数字使曲线好看。
- 只有 `assumed` 时在报告明确：这不是文献拟合值；若参数不可辨识，按 BL-4 报告组合量或限制。
- 结构变化（换模型族/状态/闭合/删减变量）→ 更新档案并归档；更新 `mechanism_audit` 与本轮证据；大自检若声称 rebuild，应同时能指出档案哪一版、哪一项改变了。

## 5. BL-7 的自检与局限

工具强制的是“没有跳过通用推理步骤”，不是“数学/生物一定正确”。在 small 自检中复核字段与内部一致性；在 large 自检的 `mechanism_audit` 中写结构审查的实质证据。不要用字数、模板重复或把同一候选换名字来满足数量；不要让档案只复述摘要结论而没有推导链。若某条约束无法确定，明确 `assumed`/`unknown` 与所需实验，而不是编造数值。

> 通用目标：对任何领域，先理解系统如何守恒、如何流动、由什么驱动、哪些尺度重要，再选择模型族与闭合形式。原文只是待预测的对象；不能把“像原文”当作建模前提，也不能把具体文献的组分/参数/公式当默认模板。
