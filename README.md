# BioModel-MATLAB · 生物系统建模 Codex 版

在 Codex 中用中文描述研究问题，连接本机 MATLAB 进行模型校验、仿真、拟合与验证。每项研究的文献、数据、图表和报告保存在各自的工作区。当前版本见 [VERSION](VERSION)，DeepSeek Harness 版见 [DHS-matlab](https://github.com/yuewu1648-spec/DHS-matlab)。

## 从 GitHub 安装

以下步骤适用于 Windows，需要 Git、Node.js 24 或更高版本，以及 Codex 桌面版或 CLI。计算需要 MATLAB R2024a 和相应工具箱的许可。离线接入检查无需启动 MATLAB。

在 PowerShell 中执行以下命令。项目指令和示例使用 `E:\GPT`，首次克隆请选择空目录。已有安装可直接在安装目录运行第三行。

```powershell
git clone https://github.com/yuewu1648-spec/Codex-matlab.git E:\GPT
Set-Location E:\GPT
.\Start-Codex.cmd --check
```

检查成功会列出 26 个工具，并返回离线状态。需要 Python 批处理和 PDF 渲染时，可在安装目录执行 `py -3.12 -m venv .venv` 和 `.\.venv\Scripts\python.exe -m pip install PyMuPDF`。详见[运行与排障](docs/USAGE.md)。涉及期刊原文的三项 MATLAB 回归测试需[另外准备测试 PDF](tests/fixtures/README.md#optional-journal-pdfs)。

2.3.0 增加[原图叠加报告](bridge/skills/bio-model-report/overlay-guide.md)。原图获准使用、坐标已标定且数据可比时，Agent 在运行目录准备 `report_overlays.json`。Codex 的 `bma_report_build` 自动生成可切换图层的 `report/overlays.html` 和整合版 `report/report_with_overlays.html`，保留基础报告。此功能使用安装目录的 `.venv\Scripts\python.exe`，只需 Python 3.10 及以上版本的标准库。没有清单时沿用原流程。盲建主文献在解封登记完成后才能参与对照。

从 2.2.x 升级时，在 Git 安装目录执行 `git pull --ff-only`，然后在 Codex 新建会话。2.2.1 修复了 Windows 换行引起的重复安装报错和工作区识别失败。无需转换原有文件或重新建立研究目录。

## 在独立文件夹建模

Agent 安装在 `E:\GPT`。第一次使用时，双击 `E:\GPT\BMA-Workspace.cmd` 创建并启用 `E:\workspace\生物系统建模`。其他课题可将对应文件夹拖到同一个脚本上，每个文件夹操作一次。已有的用户设置、旧研究和原工程保持不动。

在 Codex 桌面版直接打开该研究文件夹，确认信任后新建会话。先发送下面这段话。

> 请用 bma 离线核对当前工作区，告诉我工具数、安装目录和研究目录，不启动 MATLAB。

检查 work_dir 与打开的文件夹一致后，把论文和数据放进去，直接说明研究目标。例如：

> 请先检查 MATLAB 许可。通过后，阅读本文件夹中的论文和数据，建立动力学模型，给出参数依据、验证结果和中文报告。许可失败就停下并说明。

每个研究文件夹里的 `.codex` 和 `.agents` 仅含六个接入文件。`.tmp` 保存临时文件，`.bma\runs\<run_id>` 保存模型、图表、报告和复现材料。新工作区不会自动导入旧项目。

## 使用方式

| 场景 | 操作 |
|---|---|
| 独立工作区 | 双击 `BMA-Workspace.cmd` 启用默认文件夹，或把其他文件夹拖到脚本上，再在桌面版直接打开研究文件夹 |
| 安装目录命令行 | 双击 `Start-Codex.cmd`，只对本次进程加载项目工具 |
| 维护 Agent 或延续旧项目 | 本机直接打开 `E:\GPT` 并新建会话。只有重新安装时才需运行 `Enable-Codex-Desktop.cmd` |
| 确认工具是否连接 | 在根目录运行 `.\Start-Codex.cmd --check`。会用安装的 Codex 建立临时会话，列出工具并实际调用离线状态，无模型请求 |
| 确认 MATLAB 许可 | `.\Start-Codex.cmd --live-check` 会通过 Codex 启动 MATLAB。若许可失败，不继续仿真 |
| 运行真实计算验收 | 在许可可用时执行 `node codex/check-matlab.mjs`，核对示例模型、终点守恒和 CSV |

**安装目录验收边界**　2026-12-20，Codex 桌面会话已通过 MATLAB R2024a 在线许可检查、示例模型校验、60 秒仿真、两项守恒检查和 CSV、PNG 输出核对。独立命令行环境此前的许可连接错误未单独复测。详细记录见 [交接与验收](codex/HANDOFF.md)。

## 运行结构

Codex 根据 [项目指令](AGENTS.md) 和五份工作规范进行文献解读、机制推导、建模决策和报告编排。`codex/mcp.mjs` 通过标准输入输出向 Codex 提供 26 个工具。Node 将调用路由到 MATLAB R2024a 的 control 或 worker，使用本地文件交换 JSON。pybma 负责批处理和可恢复运行。

独立工作区中，所有调用固定使用 `project="当前工作区"`，无须每次报项目名。安装目录仍可按项目名续做旧研究。如旧项目名为“酶动力学”，输入资料放在 `E:\GPT\projects\酶动力学`，运行记录和报告保存在其 `.bma\runs\<run_id>` 下。盲建模请明确说明“主文献仅允许看摘要”，Codex 应先封印主文献。2.4.0 的 Codex 新任务默认采用 [BL-9 从基础定律推导](bridge/skills/blind-literature-modeling/references/bl-foundations.md)。先登记基础关系，再逐步推导和核验。证据不足时保留未闭合项。旧运行沿用登记版本。

[使用与排障](docs/USAGE.md) · [工具参数](docs/TOOL_REFERENCE.md) · [建模方法](docs/MODELING_METHODOLOGY.md) · [盲建模协议](docs/BLIND_PROTOCOL.md) · [版本记录](CHANGELOG.md)

## 工具一览（26）

共 **26 个工具**：25 个 `bma_*` + `matlab_status`。参数与返回结构见 [docs/TOOL_REFERENCE.md](docs/TOOL_REFERENCE.md)。

| 类别 | 工具 |
|---|---|
| 服务与运维 | `matlab_status` `bma_cancel` `bma_artifact_import` `bma_gate_waive` |
| 文献 / 证据 | `bma_literature_ingest` `bma_literature_equations` `bma_evidence_check` `bma_blind_start` `bma_blind_note` `bma_blind_check` `bma_blind_reveal` |
| 知识库 | `bma_kb_search` `bma_kb_get` |
| 规格 / 结构 / 仿真 | `bma_model_validate` `bma_model_analyze` `bma_model_simulate` `bma_model_simulate_cases` `bma_pde_simulate` `bma_advanced_solve` |
| 拟合 / 辨识 | `bma_model_fit` `bma_model_identifiability` `bma_model_sensitivity` `bma_model_selection` |
| 验证 / 交付 | `bma_model_validate_fit` `bma_report_build` `bma_codegen` |

## 已实现能力

| 层 | 能力 |
|---|---|
| 模型规格 | `bma.modelSpec.v1`：变量 / 参数 / 反应 / 输出 / 单位 / 证据；ODE、DDE（`dde23`/`ddesd`/`ddensd`）、BVP（`bvp4c`）、DAE（`ode15i` / 质量矩阵）、1D MOL PDE、原生 2D/3D PDE Toolbox；5 类内建速率 + 受限表达式 + `kind:"matlab"` 自定义函数速率；非零 Neumann / Robin 边界 |
| 校验与结构分析 | 结构化错误码 + JSON 路径 + 修复提示；化学计量矩阵、守恒律、稳态、Jacobian 稳定性、量纲检查；高维 / 非线性模型自动数值降级（`symbolic_skipped/analysis_mode`） |
| 仿真 | `ode15s` / `ode45`、时间窗 / 初值 / 参数覆盖、情景对比、时间序列 CSV 与 PNG；2 状态模型自动相图；剂量响应 / v-S / 时空场等经典形式图；原生 PDE probes 与 `field_stats` |
| 批量仿真 | `bma_model_simulate_cases` 在**同一 MATLAB 进程**内 `parfor` 并行；`options.parallel = auto / off / N`；1.4.0 在 worker 内打包摘要回传（24×foxlu，8 worker：16.6 s → 7.1 s，2.34×） |
| 参数估计 | 有界多起点 `lsqnonlin`（失败退 `fmincon`）、SE / 95% CI、R² / RMSE / NRMSE / AICc / BIC / loglik；`time_unit` 自动换算；多起点分批并行；wall-clock 超时转 fmincon |
| 可辨识性与验证 | 灵敏度矩阵秩、Fisher 信息、参数相关 / 条件数、剖面似然、Sobol 全局敏感性；k-fold 交叉验证、残差诊断、AICc 模型选择；不可辨识参数不给虚假 CI |
| 交付 | 自包含 HTML + Markdown 报告（方程、参数证据表、假设、拟合 / 可辨识性、验证、图、局限、复现命令、质量门豁免）、模型卡、独立 MATLAB 代码、可选 SimBiology 导出；`extra_sections` 内嵌图片；文献图复现矩阵 |
| 文献与证据 | PDF/DOCX/TXT/MD/HTML → 章节 / 句子 / 数值事实（值 + 单位 + 上下文 + 偏移）/ 表格；PyMuPDF 位图 + 矢量图渲染与纯 MATLAB 回退；公式层不可信时自动把公式区域渲染成高 DPI 裁图（`equations.md` 转录桩，供 Codex 逐张核对并转录为 LaTeX）；`bma_evidence_check` 把每条 quote 回原文逐字核验；DOI 摘要与文本回退 |
| BLIND-LIT | 只用主文献摘要 + 全部参考文献建模：两层封印（run + 工作区 SHA-256 登记）、逐篇 note + quote 硬核验、**B3.5/BL-7 通用机制推导档案（边界→守恒/约束→尺度→变量/闭合→≥2 候选→红队，防关键词直接套公式）**、每个大自检内嵌 ≥5 轮干净小自检与大自检 `mechanism_audit`（≥4 轮，可推倒重建）、freeze/stop 台账、伪修复拒绝、可选解封与 8 维对照 |
| 知识库 | 13 个机制 archetype + 14 条第一性原理 + 单位表（84 单位 / 20 量纲）+ 本体，均可被 `bma_kb_*` 检索并作为 spec 起点 |
| Python 编排 | `pybma`：并发池、DAG 依赖、内容寻址缓存、自适应派发、台账 / digest / SQLite 索引、残留服务器回收 |

## 工作流与质量门

### 常规建模（G0–G9）

`G0` 环境与沙箱 → `G1` 文献解析与逐字证据表 → `G2` 知识库匹配 → `G3` 竞争机制假设与可证伪预测 → `G4` 写 `bma.modelSpec.v1` → `G5` 校验到 `valid=true` → `G6` 结构分析 → `G7` 仿真 / 文献图复现 → `G8` 参数估计、可辨识性与敏感性 → `G9` 报告、模型卡与代码交付。

### 盲建模（BLIND-LIT，B0–B8）

`B0` 识别触发 → `B1` 封印主文献、只留摘要 → `B2` 从摘要立目标与成功判据 → `B3` 逐篇参考文献 note（quote 必须可在原文检索） → `B3.5` 通用机制推导（BL-7：先边界/守恒/尺度/闭合/竞争候选/红队，再写 spec） → `B4` 建模与证据分级 → `B5` 多轮自检 / 修补 / 重建模（large 含 `mechanism_audit`） → `B6` 冻结 + 停止判据 → `B7` 可选解封与 8 维对照 → `B8` 交付（`blind_summary.md`、`mechanism_derivation.md`，可选 `model_comparison.md`）。

### 硬门

- **求解器前置门 A2/A3**：任何自写 Newton / Picard / 时间步 / 参数延拓循环之前，先验证雅可比方向导数（A2）与归一化方程残差（A3），结果写入 `artifacts/solver_preflight.json`。
- **证据门**：模型 evidence 的 quote 必须在 `literature/<doc>/text.txt` 或 `blind/refs/<id>/text.txt` 中逐字出现；`missing>0` 必须修正或降级。
- **数据门**：拟合前核对时间列 / 观测列与 spec 单位，登记数据来源（measured / digitized / synthetic）。
- **验证强度**：报告区分「校准 / 复现」「留出预测」「独立验证」，同一份数据上的拟合不能称为验证。
- **豁免留痕**：确实无法执行的质量门用 `bma_gate_waive` 写 `gates.json`，报告中单独列出，不能静默跳过。

## Python 编排层 pybma

当一次建模包含多个独立或有依赖的 MATLAB 调用时，`pybma` 把「人排队等 MATLAB」变成声明式作业图。它不是第二个建模内核：spec 校验、求解、拟合、绘图仍全部由 MATLAB 完成。

| 能力 | 说明 |
|---|---|
| 并发池 | 一工作区一 MATLAB 服务器，按内存推荐并发度；`plan` / `calibrate` 先测再排 |
| DAG | 任务清单支持 `depends_on`；上游失败时下游 `SKIPPED`，不浪费长拟合 |
| 内容寻址复用 | 指纹 = `sha256(method, 物化 params, agent_version, 上游指纹)`；输入不变时 0 次 MATLAB 调用、0 个进程 |
| 断点续跑 | `--resume` 跳过台账中已成功任务；`reap` 回收残留服务器 |
| 运行摘要 | `--digest` 产出 JSON + Markdown，可直接作为 `bma_report_build` 的附录；`runs/index/digest` 不启动 MATLAB |
| 命令 | `doctor` `call` `health` `stop` `bench` `run` `plan` `calibrate` `report` `cache` `reap` `runs` `digest` `index` `stats` |

实测（Windows / R2024a）：4 工作区随机 HH 参数扫描 **2.74×**；输入不变二次运行 **2/2 CACHED、0.12 s、0 个 MATLAB 进程**；1.4.0 批量仿真 **2.34×**。总目标与 A1–A7 验收见 [docs/ORCHESTRATION_GOAL.md](docs/ORCHESTRATION_GOAL.md)，实现细节见 [docs/PY_ORCHESTRATION.md](docs/PY_ORCHESTRATION.md)。

## 已知限制

- 需要 MATLAB R2024a 与上述工具箱授权；没有「无 MATLAB」的纯 Python 计算路径。
- 每个工作区常驻 control + worker 两个 MATLAB 进程，首次启动约 20–120 s；空闲 300 s 自动回收（`BMA_IDLE_SHUTDOWN_SECONDS` 可调）。
- worker 可能被不可中断 builtin 占住；`bma_cancel(hard=true)` 通过重启 worker 中止，会丢弃该次部分计算，control 不受影响。
- 批量并行需要 Parallel Computing Toolbox；未授权或 `parfor` 序列化失败时自动回落串行并告警；冷池首次约多付 40 s。
- 原生 2D/3D PDE 不支持对流 / 各向异性张量、移动边界、DAE+PDE，也不能直接做参数拟合 / 可辨识性；需要参数估计时，必须先向用户说明并经用户明确同意后显式建立观测模型或降阶模型（**不得擅自转 1D**），否则在报告中明确“未做参数估计”。
- 1D MOL PDE 只支持规则几何与 uniform 网格；非零 Neumann / Robin 仅原生 PDE 路径支持，MOL 仍只支持零通量。`kind:"matlab"` 自定义速率不进入 1D MOL。
- SimBiology 为可选交付项；部分模型（enzyme / goodwin）数值等价性未达 1e-3，失败时回退 `.mat` + `export_simbio.m`。
- 双栏 PDF 的栏内重排未实现（Text Analytics 不暴露 x 坐标），分节不可靠时返回 `section_confidence` 与警告；扫描件 / 无文本参考文献在 BLIND-LIT 中只能 `citation_only` + `limited`。
- `pybma` 需要 Python 环境；它只做调度与证据整理，不能替代 MATLAB 校验，也不重实现 spec 语义。

## 许可

本项目以 [MIT License](LICENSE) 发布，Copyright (c) 2026 yuewu1648-spec。
