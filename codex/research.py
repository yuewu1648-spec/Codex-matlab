"""Use the installed pybma from the active research folder without changing cwd."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from pybma import cli  # noqa: E402


def main():
    base = Path.cwd().resolve()
    config = base / ".codex" / "config.toml"
    marker = "# BioModel-MATLAB workspace v1\n"
    if (not config.is_file() or not config.resolve().is_relative_to(base)
            or not config.read_text(encoding="utf-8").startswith(marker)):
        raise SystemExit("请在已启用的研究工作区根目录运行。")
    for home in (ROOT, Path("E:/matlab系统建模").resolve()):
        if base.is_relative_to(home) or home.is_relative_to(base):
            raise SystemExit("研究工作区须与安装目录分开。")
    args = cli.build_parser().parse_args()
    if getattr(args, "project_root", None) and Path(args.project_root).resolve() != ROOT:
        raise SystemExit("不能切换 Agent 安装目录。")
    if getattr(args, "server_subdir", "server").replace("\\", "/") not in ("server", "worker/server"):
        raise SystemExit("请使用当前工作区的 control 或 worker。")
    for key in ("work_dir", "work_root", "journal", "digest", "out", "db", "run_dir"):
        value = getattr(args, key, None)
        if value and not Path(value).resolve().is_relative_to(base):
            raise SystemExit("工作路径必须位于当前研究目录内。")
    for name in (".bma", ".bma/runs", ".bma/server", ".bma/worker/server", ".tmp"):
        if (base / name).resolve() != base / name:
            raise SystemExit("工作区包含重定向目录 " + name)
    return cli.main()


if __name__ == "__main__":
    raise SystemExit(main())
