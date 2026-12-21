# BL-9 从基础定律推导复杂模型

适用于 Codex 新建的 0.22.0 运行。先封印主文献、登记摘要问题，核对全部参考文献。后续使用原 run_dir。0.20 和 0.21 运行分别继续 BL-7 和 BL-8。新流程沿用原有引文核验、数值检验、模型验证、封印与停止条件。

## 1. 从哪一层开始

以研究对象的尺度和观测精度决定起点。化学动力学可以从基元反应、计量数、质量作用和物质收支出发。输运可以从小控制体的收支和通量驱动关系出发。随机过程可以从单步转移和概率守恒出发。无需把可靠的已知结论再推到微观物理，但须说明已知结论需要哪些前提，这些前提在本题中是否满足。

1. 写出被测量、输入、定义域、边界和初始条件。分清物质量、浓度、体积、面积、流量和仪器读数。列出每个跨界过程与正方向。
2. 用符号通量列未闭合关系。先在守恒量上相加，核对内部通量成对抵消。体积变化时先对浓度乘体积求导。无对应守恒量时给出适用的物理、统计或几何约束。
3. 对每个未知通量追问能从哪些事件或驱动力得到它。说明是哪条定律、哪项已知结论、哪条经核验的文献证据，或哪项额外假设。总反应计量数一般不能直接给出反应级数。只知道单调方向时保留未知函数及导数符号。
4. 列出每个变量的独立收支、单位和观测映射。无量纲化或比较时间、空间尺度，给出小参数、被忽略项和近似失效范围。快平衡、准稳态和恒定输入分别论证。无证据消去时保留原变量，禁止擅自降低空间维数。
5. 每个推导步骤给出等式、变换理由、所用前提与适用范围。先写未消元关系，经过代入、合并、移项、消元，再代回原关系。逐项审查量纲、符号、零驱动、极限、稳态与观测含义。最后根据实际所得关系识别模型类别。
6. 若具体前提存在分歧，固定其余关系，只改变该前提，推出可区分的预测。证据不足时保留共同部分和缺口。禁止先从知识库挑整套模型、根据摘要关键词套公式、换参碰运气、为数量编造分支或事后修改预测。知识库可帮助定位原理或已知结论，个案事实仍须有允许的证据。

## 2. 合成推导示例

示例是协议测试材料。测试数字仅作内部核验。完整可执行的输入见安装目录 spec/examples/physical_turnover.json，实际项目应自行从允许的证据推导。

设给定游离配体浓度 $L$。假设每个受体有一个独立位点，$U$ 和 $B$ 分别为游离、已结合的表面受体浓度，$R=U+B>0$。对于基元反应 $U+L\rightleftharpoons B$，在充分混合的稀溶液近似下，

$$
J_+=k_{\rm on}LU,\qquad J_-=k_{\rm off}B .
$$

暂不指定外部流失形式。两个池的收支为

$$
\dot U=J_{\rm in}-J_{U,\rm out}-J_++J_-,
\qquad
\dot B=J_+-J_--J_{B,\rm out}.
$$

两式相加，内部结合与解离抵消，得到 $\dot R=J_{\rm in}-J_{U,\rm out}-J_{B,\rm out}$。这一结论没有决定流失律。

在 $R$ 近似不变的快时间窗内，令 $\theta=B/R$。用 $U=R(1-\theta)$ 代入，再除以 $R$ 得到

$$
\dot\theta=k_{\rm on}L(1-\theta)-k_{\rm off}\theta .
$$

其弛豫时间为 $1/(k_{\rm on}L+k_{\rm off})$。若该尺度远小于外部驱动及周转时间，且已越过快速瞬态，可令右端近似为零。移项得到

$$
k_{\rm on}L=(k_{\rm on}L+k_{\rm off})\theta,\qquad
\theta\simeq\frac{k_{\rm on}L}{k_{\rm on}L+k_{\rm off}} .
$$

分别以零输入和 $k_{\rm on}L=k_{\rm off}>0$ 回代，可得零占有与半占有。若测量能分辨快速瞬态，应回到两池动力学。

再明确引入外部过程假设。设输入为常量 $k_s$，所有受体以 $k_d$ 作一阶流失，已结合子池另以 $k_l$ 作一阶流失。则
$J_{U,\rm out}=k_dU$，$J_{B,\rm out}=k_dB+k_lB$。代回总量式得到

$$
\dot R=k_s-k_dR-k_lR\theta .
$$

从无配体稳态 $k_s=k_dR_0$ 起步，施加同一正配体阶跃。快平衡近似下初始慢响应为 $-k_lR_0\theta$。其余量固定，$k_l$ 减半时斜率绝对值也减半。这个预测依赖上面的额外假设，不能据此宣称真实受体一定具有该内化机制。

## 3. 两次单独提交

### 第一次提交基础关系

调用 bma_blind_check，action="foundations"，传 foundations_json。字段如下。

- schema 为 bma.foundations.v1。boundary、targets、scales、balances 沿用 bl-mechanism-reasoning.md 第 2 节同名字段。balances 写未闭合收支与通量，不提前指定整套方程。
- symbols 逐项给 id、unit、meaning、role。role 为 state、parameter、input、algebraic、time 或 coordinate。id 是合法的 MATLAB 标识符。pred 保留给回代。
- principles 各有 id、kind、statement、domain。基础定律 law 写 name、applies。已知结论 result 另写 source，给出原定理、条件和本题适用性。使用参考文献时以 R1#1 等编号和 anchor 定位。evidence 必须给 source、anchor，个案假设 assumption 给 falsifier。不得把经验曲线换名为通用定律。
- gaps 是尚未解决的闭合缺口，每项给 unknown、needed。无缺口填 []。只要有缺口，先交付未闭合关系、已知约束和所需证据，保持封印，不得宣告 stop 通过。
- 工具返回 foundations.sha256、revision、gaps、path。快照位于 blind/foundations/revN.json。人读版是同目录的 revN.md，未闭合时一并交付。补充笔记、改变目标、推翻前提时重新登记，写 revision_reason 说明依据。不能直接修改快照。

### 第二次提交逐步推导

调用 bma_blind_check，action="derivation"，传 derivation_json。schema 为 bma.physicalDerivation.v1。填入刚才返回的 foundation_sha256、推导得到的 model_class 和下列字段。不要再提交 candidates、selection 或重复的基础字段。

- steps 按依赖顺序列 {id, op, args, unit, uses, why}。args 为字符串数组，只引用已登记的量、较早的步骤或非负数字字面值。uses 是前提编号数组。why 说明数学变换与物理含义。步骤必须进入最终式或残差。加减比较用相同单位，指数及对数的自变量须无量纲。
- mass_action 从速率常数开始，逐个列基元反应物，重复参与用重复因子。其余运算包括二元 add、sub、mul、div、pow、min、max 和一元 exp、log、sqrt。多步运算逐行列出，禁止将整式作为单一输入。恒定源可用单个参数的零级过程并解释条件。
- equation_derivations 沿用 bl-equations.md 的 model、target、basis、source、anchor、reason、domain、falsifier、tests 和速率的 stoichiometry。用 step 指向最终步骤，直接测量可指向符号。平衡、降阶和热力学另用 residual_step 指向含 pred 的未消元原关系，禁止依赖最终解。不要传 candidate、premise、substitutions、residual。每个模型的速率、代数变量和输出都要覆盖。
- predictions 至少一项，写 model、target、input、before、after、relation、why、falsifier。选同一速率或代数式的两个检验点，序号从 1 起，只有 input 对应的输入发生变化。relation 为 increase、decrease、equal 或 ratio。ratio 另给 factor，表示后值除以前值。先从独立约束求预期，工具会再次计算各点。系统层面的动态预测还需要在 B4 另行验证。
- red_team 沿用 bl-mechanism-reasoning.md 的审查字段。每次重交写 revision_reason，定位最早不成立的步骤。基础改变时可推倒其全部下游结果，保留封印、证据与历史，不换 run。
- 核对 derivation_result.expanded 后才写规格。程序会按括号与运算次序核验。不能为了匹配而篡改预期。检查范围包括受支持的速率、代数量、输出和计量。PDE 边界、离散化、外部函数等未覆盖内容仍须逐式推导并单独核验，不能借机降维。

## 4. 验收

每轮大自检附带当前主模型 model_specs。mechanism_audit 除 name、result、evidence 外还需 step 对应当前版本的步骤。不能跳过或重复粘贴相同证据。建议分别挑战基本过程、近似与尺度、观测映射和扰动预测。重交前提或推导后旧轮次归档，保留未解决问题，重新核验再冻结。无等价模块时不强行构造第二种写法。

程序检查的是依赖、展开、部分单位、数值回代和模型一致性。定律是否适用于对象、参考文献是否足以推出某项假设、证据是否独立，仍需依据原理和研究条件逐项判断。报告须区分解析推导、条件预测、数值一致性和独立验证。
