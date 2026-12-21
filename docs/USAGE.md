# Codex 运行与排障

## 独立研究文件夹

1. 双击 `E:\GPT\BMA-Workspace.cmd` 创建并启用 `E:\workspace\生物系统建模`。其他研究可将文件夹拖到该脚本上，也可用 `node E:\GPT\codex\workspace.mjs "D:\研究\课题 A"` 创建或启用指定目录。
2. 直接在 Codex 桌面版中打开该研究文件夹，确认信任并新建会话。脚本不改全局设置。只有 `.codex/config.toml` 和 `.agents/skills` 下五个入口文件会被新增。重复运行会保留相同文件。从 2.2.1 起，工作区标记支持 LF 和 CRLF 换行。若同名文件的内容有其他差异，安装会在写入前停止，请保留原文件并选择干净的目录。
3. 可发送“请用 bma 离线核对当前工作区”。工具参数为 `{"project":"当前工作区","offline":true}`。应看到 26 个工具、`project_root=E:\GPT` 和指向所选目录的 work_dir。选错目录或缺少工作区标记时，请重新打开实际研究文件夹。
4. 一项研究一个文件夹，每次调用固定使用 `project="当前工作区"`。正式计算前用 `{"project":"当前工作区"}` 在线检查 MATLAB。`.bma\runs\<run_id>` 内的 models、figures、report 保存模型、图片和报告。控制服务在 `.bma\server`，计算服务在 `.bma\worker\server`，临时文件在 `.tmp`。不要在工作区之间复制服务状态、队列、封印或 PID。
5. 直接调用工具时从启用的研究文件夹执行 `node E:\GPT\codex\bma.mjs --workspace-here matlab_status`（在线）。在安装目录执行 `node codex/launch.mjs --check-workspace`，可用两个一次性文件夹离线验证切换，不改变用户信任设置。

### 从研究文件夹使用 Python

以下命令从已启用的研究目录调用安装目录中的 pybma，列出本目录已有运行。它不会启动 MATLAB。批处理仍从当前目录解析文件和保存默认台账。所有输出路径都应在当前文件夹内。

```powershell
E:\GPT\.venv\Scripts\python.exe -I -B E:\GPT\codex\research.py runs
```

## 安装目录与旧项目

安装目录是 `E:\GPT`。推荐从根目录双击 `Start-Codex.cmd`，或在 PowerShell 中执行 `.\Start-Codex.cmd`。启动器寻找已安装的 Codex CLI，用本次启动参数加载 bma 服务。默认保留用户原有登录和模型设置。需要 Node.js 24，找不到 Codex 时可用环境变量 `CODEX_CLI_PATH` 指向安装的 codex.exe。后台计算需要 MATLAB R2024a 和对应任务使用的工具箱。

桌面版可在文件资源管理器手动运行一次 `Enable-Codex-Desktop.cmd`。它只在本工程生成 `.codex/config.toml` 和 `.agents/skills` 下的五份工作规范及参考资料。桌面和独立工作区安装器在比较 UTF-8 格式的 Markdown 和 TOML 文件时，仅忽略 LF 与 CRLF 的差异，并保留原文件。改动正文、空格或文件末尾的换行数量仍会使安装器在写入前停止。它不修改全局配置或设置信任。确认来源后在 Codex 打开并信任项目，创建新会话。已有配置时可用 `node codex/launch.mjs --config-template` 查看 bma 小节，保留原有条目，避免重复定义。重新安装 Node 或移动项目后重新核对绝对路径。

在桌面版对话中请 Codex 调用 `matlab_status`，传入 `{"project":"接入检查","offline":true}`。预期返回 `mode=offline`、工具数 26 和本机目录。桌面版里的验收须在该会话直接调用工具，独立命令行自检只证明单独启动的连接有效。

## 建模请求

先说明研究问题和文献边界。若限制主文献仅看摘要，须在首次打开主文献前声明。已接触全文的会话不能用作盲建模。独立研究按文件夹分开，安装目录内的旧研究按项目名分开。同一任务续做应沿用 run_dir，避免串用结果。

以下参数示例用于安装目录。所有 MCP 工具都要传 project，不能传 work_dir。带 _json 后缀的字段按接口要求传 JSON 字符串。

```json
{"project":"酶动力学","spec_path":"spec/examples/enzyme_mm.json"}
```

Node 直接调用时项目名写在命令行，JSON 文件只含工具参数。下面前两条仅检查接口，第三条需要有效许可。

```powershell
node codex/bma.mjs --describe bma_model_validate
node codex/bma.mjs --check bma_model_validate codex/example-validate.json
node codex/check-matlab.mjs
```

同一 MCP 连接会复用同一项目的服务。控制进程检查成功后再启动工作进程。繁忙时状态请求返回快照，取消请求可直接送达。普通调用不能同时改写同一个项目。默认闲置 300 秒回收本连接启动的后端。直接 CLI 命令在结束时释放自己启动的进程。

## 故障定位

| 现象 | 检查 |
|---|---|
| 找不到工具 | 先确认在正确目录和新会话中，再用 `.\Start-Codex.cmd --check` 验证独立 CLI 接入 |
| 有 MATLAB 程序但许可签出失败 | 检查研究目录的 `.bma\server\matlab-stdout.log`。当前环境曾返回 -15 / 10013。保留日志，先确认该环境可正常取得许可，避免反复重试 |
| 公式或图像无法解析 | 确认 `.venv\Scripts\python.exe` 能导入 pymupdf，或指定 `BMA_PYTHON`。用户显式解释器优先。项目使用 Python 3.12 和 PyMuPDF 1.28.2 |
| 实际计算失败 | 核对 run_dir、工具警告和模型校验结果。参考 `bridge/skills/matlab-modeling-troubleshooting/SKILL.md` |

离线验收运行 `pwsh -NoProfile -File scripts/check_agent.ps1 -Quick`。它检查文件清单、工具、项目工作规范和真实 Codex 的离线调用，不判断数学正确性。Python 编排测试运行 `.\.venv\Scripts\python.exe -B -m unittest discover -s tests`。

[Codex MCP 文档](https://developers.openai.com/codex/mcp/) · [项目配置](https://developers.openai.com/codex/config-basic/) · [项目工作规范](https://developers.openai.com/codex/skills/)
