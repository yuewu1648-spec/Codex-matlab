// Optional post-processor for the shared Codex CLI and MCP report builder.
// The executable and script are resolved only from the installation directory.
import fs from 'node:fs'
import path from 'node:path'
import {execFile} from 'node:child_process'
import {promisify} from 'node:util'
import {fileURLToPath} from 'node:url'

const invoke = promisify(execFile)
const script = fileURLToPath(new URL('../bridge/skills/bio-model-report/overlay_report.py', import.meta.url))

export async function postprocessOverlays(root, workDir, result) {
  if (!result.report_html || result.ok === false || result.start_error) return ''
  const html = path.resolve(workDir, result.report_html)
  const run = path.dirname(path.dirname(html))
  if (path.relative(path.join(workDir, '.bma', 'runs'), path.dirname(run)) ||
      path.relative(path.join(run, 'report', 'report.html'), html) ||
      !fs.existsSync(path.join(run, 'report_overlays.json'))) return ''
  const relative = path.relative(workDir, run)
  try {
    const exe = path.join(root, '.venv', 'Scripts', 'python.exe')
    const {stdout} = await invoke(exe, ['-I', '-B', '-X', 'utf8', script, '--run', relative],
      {cwd:workDir, windowsHide:true, timeout:120000, maxBuffer:4*1024*1024})
    const meta = JSON.parse(stdout)
    if (meta.status !== 'rendered') return ''
    result.figure_overlays = meta
    const files = meta.files.map(f => path.join(relative,f))
    return ['','原图叠加已处理 '+meta.overlaid+'/'+meta.panels+' 个面板。',
      ...files.map(file => '- '+file),
      ...(meta.warnings.length ? ['有 '+meta.warnings.length+' 条图层提示，请检查 overlay_card.json。'] : [])
    ].join('\n')
  } catch (err) {
    const why = err.code === 'ENOENT' ? '请检查安装目录中的 .venv/Scripts/python.exe。'
      : String(err.stderr || '请检查组件安装及叠加清单。').trim().slice(0,450)
    result.figure_overlays = {status:'skipped', warnings:[why]}
    return '\n原报告已保留。本次未输出叠加版。'+why
  }
}
