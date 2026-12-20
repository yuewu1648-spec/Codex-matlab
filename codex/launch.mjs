// Launch the installed Codex CLI with an in-memory, project-scoped MCP definition.
// Do not change the user's model, authentication, approval rules, sandbox or global config.
import {spawnSync} from 'node:child_process'
import fs from 'node:fs'
import path from 'node:path'
import {fileURLToPath} from 'node:url'
import {root} from './bma.mjs'

export function findCodex() {
  const candidates = [process.env.CODEX_CLI_PATH]
  const binary = process.platform === 'win32' ? 'codex.exe' : 'codex'
  for (const dir of (process.env.PATH || '').split(path.delimiter)) {
    if (dir && path.isAbsolute(dir)) candidates.push(path.join(dir,binary))
  }
  if (process.env.LOCALAPPDATA) {
    const dir = path.join(process.env.LOCALAPPDATA,'OpenAI','Codex','bin')
    if (fs.existsSync(dir)) {
      const installed = fs.readdirSync(dir).map(d=>path.join(dir,d,binary))
        .filter(p=>fs.existsSync(p)).sort((a,b)=>fs.statSync(b).mtimeMs-fs.statSync(a).mtimeMs)
      candidates.push(...installed)
    }
  }
  const cli = candidates.find(p=>p && path.isAbsolute(p) && fs.existsSync(p) && fs.statSync(p).isFile())
  if (!cli) throw Error('未找到 Codex。请安装 Codex CLI，或将 CODEX_CLI_PATH 设为 codex.exe 绝对路径。')
  return cli
}

const quote = p=>JSON.stringify(p.replaceAll('\\','/'))
export const settings = {
  command:quote(process.execPath),
  args:'['+quote(path.join(root,'codex','mcp.mjs'))+']',
  cwd:quote(root),
  startup_timeout_sec:20,
  tool_timeout_sec:6300,
  env_vars:'["BMA_MATLAB_EXE", "BMA_PYTHON", "BMA_IDLE_SHUTDOWN_SECONDS"]'
}
const pairs = Object.entries(settings).map(([k,v])=>k+' = '+v)
export const cliArgs = ['-C',root,'-c','mcp_servers.bma={'+pairs.join(', ')+'}']
export const toml = '[mcp_servers.bma]\n'+pairs.join('\n')+'\n'

async function main() {
  const [mode] = process.argv.slice(2)
  if (mode === '--config-template') return process.stdout.write(toml)
  if (mode === '--check' || mode === '--live-check' || mode === '--check-workspace') {
    const {verifyCodex} = await import('./verify-codex.mjs')
    return verifyCodex(mode === '--live-check',mode === '--check-workspace')
  }
  if (mode) throw Error('Usage: Start-Codex.cmd [--check | --check-workspace | --live-check | --config-template]')
  const proc = spawnSync(findCodex(),cliArgs,{cwd:root,stdio:'inherit'})
  if (proc.error) throw proc.error
  process.exitCode = proc.status ?? 1
}
if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main().catch(e=>{console.error(e.message); process.exitCode=1})
}
