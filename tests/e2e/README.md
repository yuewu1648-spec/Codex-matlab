# Codex 端到端验收

1. 从工程根目录运行 `.\Start-Codex.cmd --check`。需列出 26 个工具并返回离线状态。
2. 用 `.\Start-Codex.cmd --live-check` 检查 MATLAB 服务，许可失败时保留日志并停止。
3. 执行 `node codex/check-matlab.mjs` 检查规格、仿真与时间序列输出。
4. 在新的 Codex 对话里要求“在独立项目验收酶动力学中，根据 tests/fixtures/literature/enzyme_kinetics/paper.md 构建模型、估计参数、分析可辨识性并交付中文报告”。核对文献引文、假设、验证强度、必备图和复现入口。
5. 盲建模另使用独立项目与未接触全文的会话。核对主文献封印、逐篇笔记、机制推导、嵌套自检、冻结与解封许可。回归脚本位于 matlab/tests/test_blind_*.m。
