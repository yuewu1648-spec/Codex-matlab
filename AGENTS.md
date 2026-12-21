# 生物系统建模 · BioModel-MATLAB

本工作区由 ChatGPT / Codex 接手。交流和研究报告默认使用中文。Agent 的安装与开发根目录为 `E:\GPT`，新研究优先使用独立工作区，原 DeepSeek Harness 工程 `E:\matlab系统建模` 仅作只读对照。不要在原目录启动服务、写入产物、同步改动或改动原插件安装。

## 独立工作区

在带有 `# BioModel-MATLAB workspace v1` 标记的研究文件夹中，以下规则优先于安装目录模式及规范示例。

1. 一个文件夹对应一项研究。所有 bma 调用都传 `project="当前工作区"`，省略 work_dir。先调用 `matlab_status(project="当前工作区", offline=true)`，核对 work_dir 就是当前会话的研究文件夹，project_root 是 `E:\GPT`。若路径不符，停止写入并说明，禁止回退到安装目录。
2. 输入、临时文件、运行、盲建模封印和交付均留在本研究文件夹内。先核对本目录的 `.bma\runs`，续做同一任务时复用原 run_dir。文献边界、盲建模、科学计算前在线检查与下方建模约定始终有效。交付时用完整路径指出报告、图表和可复现文件。
3. 下方 docs、bridge、spec、codex、.venv 均相对于 `E:\GPT`，只读引用。独立工作区运行 Python 时使用 `E:\GPT\.venv\Scripts\python.exe -B`。在研究文件夹根目录运行 `E:\GPT\.venv\Scripts\python.exe -I -B E:\GPT\codex\research.py runs` 可离线列出本目录的运行，其他 pybma 命令用同一入口。直接调用 CLI 须从本研究文件夹执行 `node E:\GPT\codex\bma.mjs --workspace-here 工具名 参数文件.json`。禁止调用安装目录的命名项目入口代替本工作区。
4. 若 bma 未加载，确认用户已对本目录运行 `E:\GPT\BMA-Workspace.cmd` 并在 Codex 打开、信任本目录后新建会话。不要自行更改信任、全局设置或其他工作区。

## Codex 主入口

本工程为 BioModel-MATLAB，当前版本见 `VERSION`。Codex 负责文献解读、机制假设、建模决策和中文交付。MATLAB R2024a 负责规格校验、求解、拟合、验证和作图。pybma 负责批处理与运行台账。旧安装说明和配置仅作历史资料，禁止把 legacy/dsh 当作当前项目指令。

1. 优先在可用工具中查找 bma 服务的 matlab_status 和 bma_* 方法。每次调用显式传 project 项目名，省略 work_dir。只有在安装目录内维护或延续旧项目时，才选择固定的简短项目名，研究文件保存在 `E:\GPT\projects\<项目名>`。检查已有运行记录，后续请求沿用 run_dir。读取主文献前先分辨是否为盲建模。
2. 在安装目录内只检查 Codex 接入时使用 `matlab_status(project="接入检查", offline=true)`。两种模式均在科学计算开始前用同一研究项目的 `matlab_status(project="项目名")` 检查版本、许可、control 与 worker 状态。若报告许可失败，保留日志，停止重试，说明未运行部分。不得将离线状态、假服务或旧验收报告当作已完成的 MATLAB 计算。
3. 在安装目录内未发现 bma 服务时可在该目录运行 `node codex/launch.mjs --check` 诊断新连接。当前会话可直接使用 `node codex/bma.mjs --describe 工具名` 及 `node codex/bma.mjs 项目名 工具名 参数文件.json`。CLI 的项目名在命令行传入，参数文件不包含 project 或 work_dir。长任务可按 `codex/check-matlab.mjs` 复用 openProject，并在 finally 中关闭连接。
4. 离线数据整理及 pybma 使用 `.venv\Scripts\python.exe`。跨项目输入只读。任何运行不得沿用旧服务状态、队列或 PID。报告交付时给出产物路径、证据、限制与复现方法。工作流原文位于 `bridge/skills`，按任务查阅。需要对比历史时见 `codex/HANDOFF.md`。

## 建模约定

1. 接到建模任务时先看 `docs/MODELING_METHODOLOGY.md`、`bridge/skills/bio-modeling-workflow/SKILL.md` 与其 references。按 G0–G9 执行，先确认环境、工具箱、写入边界，再解析文献、核验逐字证据和图表。公式层损坏时逐张读原图转录。将直接证据、推断与假设分开。
2. 从边界、守恒、尺度和观测量出发，提出可证伪预测，有依据时比较竞争机制。使用 `bma.modelSpec.v1`，校验通过后做结构分析、仿真与图表对照。自写迭代求解器先做 A2 雅可比方向导数和 A3 归一化残差检查。不得擅自将原生 2D/3D PDE 降为 1D。
3. 拟合和可辨识性见 `bridge/skills/model-fit-identifiability/SKILL.md`。核对实测、数字化或合成数据来源、时间、单位及观测映射。区分校准、留出预测与独立验证。不可辨识参数不报虚假置信区间。缺数据或无法通过检查时写明影响、降级和豁免记录。
4. 交付见 `bridge/skills/bio-model-report/SKILL.md`。保留模型、参数、图表、指标、失败记录、复现命令、代码与中文报告。只将本次实际执行且有记录的检验标为通过。

## 盲建模

用户限制主文献只读摘要或要求盲建模时，**在打开主文献前**先读 `docs/BLIND_PROTOCOL.md`、`bridge/skills/blind-literature-modeling/SKILL.md` 及其 references。先封印，再从允许的摘要与全部参考文献立目标和证据。不得通过搜索、图表、旧报告或缓存绕过封印。

新盲建按 B0–B8 执行。Codex 默认启用 BL-9（rules_version 0.22.0）。B3 后先读 `bridge/skills/blind-literature-modeling/references/bl-foundations.md`，提交 `action="foundations"`。从本问题尺度上可辩护的基本定律、基元过程与未闭合收支出发。已知定理、实测证据、条件假设分开列明。只在具体前提存在分歧时比较局部假设，禁止预选模型、从模板拼装复杂方程或为数量要求凑候选。逐步代入、消元、回代，预登记可反驳的预测，提交 `action="derivation"` 通过后再写规格。无法闭合时交付部分推导和缺口，保持封印。

默认至少 4 轮干净大自检，每轮内嵌至少 5 轮干净小自检。大自检逐项对照推导步骤、实际模型与新证据。基础假设被推翻时可以从未闭合关系重建，保留历史，重新验证。通过停止条件仍须用户授权才能解封。旧 run 沿用登记的规则，0.20/0.21 分别按 BL-7/BL-8 处理。

## 开发维护

接口映射见 `docs/TOOL_REFERENCE.md`、`bridge/lib/tools.js` 和 MATLAB 分发实现。排障见 `bridge/skills/matlab-modeling-troubleshooting/SKILL.md`。变更前读 `docs/VERSIONING.md` 和相关测试。不要把历史验收记录当成本机测试结果。
