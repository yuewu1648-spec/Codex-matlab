# Codex 版发布与隔离

2.1.0 加入独立研究工作区，保留安装目录的命名项目模式。2.0.0 记录宿主和外部工具调用约定的切换。科学规格保持 bma.modelSpec.v1，盲建模按各 run 中的 rules_version 执行。版本来自 VERSION 与 bridge/package.json，发布说明写入 CHANGELOG.md。

- 新增兼容能力递增次版本，修复递增补丁，破坏已发布的工具名、必填参数、协议或后端兼容性时递增主版本。
- 从工作区根目录运行 `pwsh -NoProfile -File scripts/update_agent.ps1 -Version <版本> -Note <说明> -Seal`。若仅刷新清单，用 `pwsh -NoProfile -File scripts/make_manifest.ps1`。清单包含 Codex 入口、工作规范和后端，排除本机虚拟环境、生成的桌面配置、运行产物与历史归档。
- 使用 `pwsh -NoProfile -File scripts/check_agent.ps1 -Quick` 验收。取得 MATLAB 许可后去掉 -Quick 进行真实计算检查。记录每次测试的环境和实际结果。
- 项目资料与源码分离。更新不覆盖 projects、用户配置或外部原工程。升级后应核对桌面版安装副本与 bridge/skills 的差异，避免应用旧规则。
- 首次迁移前的 Git bundle 只包含 1.9.0 及以前已提交历史，1.10.0 工作树仍以保留的原目录为准。回退需同时恢复对应的源码和配置，不得仅改版本号。
