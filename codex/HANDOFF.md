# Codex 接手与验收记录

## 2.4.0 · 2026-12-21 · 从基础定律推导

当前 Codex 新建盲建运行采用 0.22.0。见 [工作流程和示例](../bridge/skills/blind-literature-modeling/references/bl-foundations.md)。旧任务按原协议续做。文件校验改为显式读取实际字节，旧运行和封印保留兼容读取。旧记录无法补证原来未记录的内容，不能当成重新核验过的证据。

Windows 本机 MATLAB R2024a 运行 `run_all_tests('Filter','test_blind_')`，9 项通过，包含前提缺口、原式回代、错误预测、未登记输入、版本归档、封印与旧版兼容。另用 `node codex/check-blind.mjs` 启动本地 MCP 处理合成材料。测试项目固定为“盲建推导验收”。按默认版本登记前提、导出三条关系、核验后实际求解，与解析曲线 `R=1+exp(-2*t)` 对照 101 点，最大绝对误差约 6.25 × 10⁻⁶ µM。该命令每次创建独立的合成验收运行，保留推导、模型和 CSV，不执行解封。例题检验计算与接口，不能证明真实机制或衡量未知论文的盲建命中率。

## 2.1.0 · 2026-12-20 · 独立研究工作区

运行 `BMA-Workspace.cmd` 可启用 `E:\workspace\生物系统建模`，也可将其他研究文件夹拖到脚本。它添加六个接入文件，不复制 MATLAB、Python 环境和已有运行。使用方法见 [运行与排障](../docs/USAGE.md)。

本机通过 `node codex/launch.mjs --check-workspace` 离线核对。临时配置只信任测试用的两个空文件夹。真实 Codex 客户端发现 26 个工具和五个项目工作流，未传命令行 MCP 覆盖参数。两个独立会话按 A → B → A 顺序调用离线状态，三次均返回对应文件夹。自动化测试另用模拟调用检查同名 run 的读写隔离、目录跳转拒绝和已有配置保护。用户随后启用了 `E:\workspace\生物系统建模`。现场核对六个文件与模板逐字节一致，按生成的配置从该目录启动 stdio 连接，离线状态返回 2.1.0、26 个工具、`project_root=E:\GPT` 和正确的 work_dir。传入其他项目名被拒绝。通过 `codex/research.py runs` 查询该目录为 0 条运行，与磁盘相符。离线核对未创建运行、临时目录或新研究文件。未更改用户的信任设置，未在此目录启动 MATLAB 或测试桌面窗口内的会话。

## 2.0.0 · 2026-12-20 · 安装目录 `E:\GPT`

## 版本与范围

原工程位于 `E:\matlab系统建模`。迁移基线为其 1.10.0 工作树，包括主分支 37cedae 上的 27 项修改和 6 个新增文件。接手时 438 个文件逐个比对一致。1.9.0 主分支的历史另存于 `git-init-backup/source-main.bundle`。旧安装资料、基线清单和迁移前的交接说明保存在 legacy/dsh，供历史对照。不要把备份目录改回 .git。没有向外部仓库推送。

2.0.0 采用 Codex 宿主，保留 bma.modelSpec.v1、BLIND-LIT 0.20.0 和原数学模型。仓库中有意保留历史验收数据，不能将旧 MATLAB 测试结果当作本次验收。用户已有 DSH 会话和研究运行没有导入此目录。

## 桌面版接入核对

用户已运行 Enable-Codex-Desktop.cmd。项目配置和五个工作流目录共 14 个文件，逐字节对比一致。用户配置已将 E:\GPT 标记为 trusted。未改动全局设置。

使用本机安装的 Codex app-server 进行项目级验收。测试使用临时配置目录，仅复用已确认的本项目信任状态，未注入命令行 MCP 覆盖参数。skills/list 返回 5 个启用的项目工作流，无项目解析错误。mcpServerStatus/list 返回 bma 的全部 26 个工具。新临时会话通过 mcpServer/tool/call 调用 matlab_status，收到 offline 模式的桌面接入检查项目路径。此次验收没有操作已打开的桌面聊天窗口，没有登录或模型请求。

## 本机检查

| 检查 | 结果 |
|---|---|
| 本机 Codex CLI | 0.179.0-alpha.5.1。真实 app-server 的临时会话发现 26 个工具并调用离线 matlab_status，项目名与目录正确。未发起付费模型回合 |
| Node.js 24 | 9/9 通过。覆盖工具接口、参数与目录、模拟 control/worker 通信、BL-7 推导、许可拒绝、并发与取消、桌面安装的冲突处理 |
| 五份工作规范 | 严格检查无错误、无警告，覆盖 26/26 个工具 |
| Python 编排 | Python 3.12.14 和 3.14.7 各 41/41 通过。回退清理仅作用于当前 Python 直接创建的子进程 |
| PDF | 项目虚拟环境使用 Codex Python 3.12 与本机缓存中的 PyMuPDF 1.28.2。示例 paper.pdf 共 5 页，抽取 13,389 字符。第一页公式检查结果为 clean_text。示例未检出独立图块，不能据此声称已测试所有渲染分支 |
| MATLAB | 先前的独立检查环境报许可连接错误 -15 / 10013。2026-12-20 桌面会话通过 bma 调用 MATLAB R2024a，control 和 worker 均就绪，10 项工具箱许可检查通过。此次未测拟合、报告或 MATLAB 调用 Python |

### 桌面会话计算验收

项目 `handoff-check`，运行 `r-20261220-182208-635-d091bb`。依次调用在线 `matlab_status`、`bma_model_validate`（输入 `spec/examples/enzyme_mm.json`）和 `bma_model_simulate`（沿用校验返回的 run_dir 和 spec_path）。规格有效，11 项单位检查通过。示例参数 kf、kr、kcat 缺少文献证据，本次仅检验计算链路。

在该项目的 `.bma/runs/r-20261220-182208-635-d091bb/` 下核对了 `data/sim-20261220-182235-814-d091bb/timeseries.csv` 和 `figures/timeseries_sim-20261220-182235-814-d091bb.png`。CSV 的 601 个时间点从 0 到 60 秒严格递增，各列均为有限值。按 CSV 计算，E + ES 与初值的最大绝对偏差为 5.52×10⁻¹¹ μM，S + ES + P 为 1.01×10⁻⁶ μM 以内，均低于 10⁻⁵ μM。终点 P 约为 10 μM，接近耗尽的 S 和 ES 出现 10⁻¹⁰ μM 量级或更小的数值负偏差。

## 复核

- `.\Start-Codex.cmd --check` 通过已安装的 Codex 客户端验证注册和一次请求。它不检查用户登录、桌面会话或 MATLAB 许可。
- `.\Start-Codex.cmd --live-check` 通过 Codex 请求 MATLAB 状态。日志在 `projects\handoff-check\.bma\server\matlab-stdout.log`。许可连接问题解决后再试。
- `node codex/check-matlab.mjs` 校验自带的 enzyme_mm 示例，仿真至 60 秒，检查两项终点守恒量和时间序列 CSV。此步骤依赖许可。
- `pwsh -NoProfile -File scripts/check_agent.ps1 -Quick` 检查本版文件清单与接口。桌面版已安装。使用时从 E:\GPT 打开新会话以加载项目设置。
