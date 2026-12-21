// Shared implementation for Codex MCP and direct CLI calls.
import fs from 'node:fs'
import {postprocessOverlays} from './overlay-hook.mjs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { isHeavyMethod } from '../bridge/lib/index.js'
import { TOOL_SPECS } from '../bridge/lib/tools.js'
import { MatlabBridge, BmaRpcError } from '../bridge/lib/bridge-client.js'
import { readAgentVersion } from '../bridge/lib/version.js'

import {root,externalRoot,currentProject,checkWorkspace,activeWorkspace} from './workspace-paths.mjs'
export {root}
const info = readAgentVersion(root)
const registry = new Map(TOOL_SPECS.map(t => [t.name, t]))
function lookup(name) {
  const tool = registry.get(name)
  if (!tool) throw Error('Unknown tool: ' + name)
  return tool
}

export function prepare(name, args = {}) {
  const tool = lookup(name)
  if (!args || typeof args !== 'object' || Array.isArray(args)) throw Error('Expected a JSON object')
  for (const [key, value] of Object.entries(args)) {
    if (key === 'work_dir') throw Error('Use the project argument to select a workspace')
    if (!Object.hasOwn(tool.parameters, key)) throw Error('Unknown argument: ' + key)
    if (typeof value !== tool.parameters[key].type) throw Error('Wrong type: ' + key)
  }
  for (const [key, field] of Object.entries(tool.parameters)) {
    if (field.required && (!Object.hasOwn(args, key) || args[key] === '')) throw Error('Missing: ' + key)
  }
  // Only the creation of a Codex run selects defaults. Resume uses the stored protocol.
  if (name === 'bma_blind_start') {
    const derive = args.derive_first ?? true
    if (!derive && args.first_principles) throw Error('first_principles requires derive_first')
    args = {...args, derive_first:derive, first_principles:args.first_principles ?? derive}
  }
  return { name, method: tool.method, target: isHeavyMethod(tool.method) ? 'worker' : 'control',
    params: tool.buildParams(args), timeoutMs: Math.max(60_000, tool.timeoutMs - 20_000) }
}

class LocalBridge extends MatlabBridge {
  state() {
    const state = super.state()
    if (state && this.external && (!state.work_dir || !state.project_root ||
        path.relative(this.workDir,state.work_dir) || path.relative(root,state.project_root) ||
        state.server_subdir?.replaceAll('\\','/') !== this.serverSubdir)) {
      throw Error('工作区含其他目录或服务的状态，已停止连接。请先核对 '+this.stateFile)
    }
    return state
  }
  async waitForReady() {
    try {
      return await super.waitForReady()
    } catch (err) {
      // Do not let the upstream generic crash retry loop repeat a license denial.
      if (/License checkout failed|License Manager Error/i.test(err.message)) {
        throw new BmaRpcError('BMA_LICENSE_ERROR', err.message)
      }
      throw err
    }
  }
}

export function projectDir(project,workspace=null,runDir) {
  if (workspace !== null) {
    if (project !== currentProject) throw Error('本研究文件夹只接受 project="当前工作区"。')
    const base=externalRoot(workspace)
    checkWorkspace(base,runDir)
    return base
  }
  if (typeof project !== 'string' || !/^[\p{L}\p{N}_-]{1,100}$/u.test(project)
      || /^(?:con|prn|aux|nul|com[0-9]|lpt[0-9])$/i.test(project)) throw Error('Invalid project name')
  const workDir = path.join(root, 'projects', project)
  for (const dir of [path.dirname(workDir), workDir, path.join(workDir,'.bma'), path.join(workDir,'.tmp')]) {
    if (fs.existsSync(dir) && fs.lstatSync(dir).isSymbolicLink()) throw Error('Linked project path: ' + dir)
  }
  return workDir
}

export function openProject(project,workspace=null) {
  const workDir = projectDir(project,workspace)
  fs.mkdirSync(workDir, {recursive:true})
  const opts = { workDir, projectRoot: root }
  const control = new LocalBridge(opts)
  const worker = new LocalBridge({...opts, serverSubdir:'worker/server'})
  if (workspace !== null) {
    control.external = worker.external = true
    control.state()
    worker.state()
  }
  return {
    workDir,
    snapshot() {
      const c = control.healthSync()
      const w = worker.healthSync()
      return {control:c,worker:w}
    },
    async call(name, args = {}) {
      const t = prepare(name, args)
      if (workspace !== null) projectDir(project,workspace,args.run_dir)
      let result
      if (name === 'matlab_status') {
        const c = await control.health()
        const w = c.ok ? await worker.health() : {server_alive:false, skipped:true}
        result = {...c, worker:w, ok:Boolean(c.ok && w.ok)}
      } else if (name === 'bma_cancel') {
        const cfg = {hard:t.params.hard, graceMs:Math.max(0,t.params.grace_seconds)*1000}
        const [c,w] = await Promise.all([control.cancel(cfg), worker.cancel(cfg)])
        result = {control:c, worker:w, cancelled:Boolean(c.cancelled || w.cancelled)}
      } else {
        const bridge = t.target === 'worker' ? worker : control
        result = (await bridge.call(t.method, t.params, {timeoutMs:t.timeoutMs})).result
      }
      const failure = result.start_error || result.worker?.start_error
      const summary = failure?.code === 'BMA_LICENSE_ERROR'
        ? 'MATLAB 许可检查失败，已停止重试。请先确认当前执行环境能取得许可。\n' + failure.message
        : lookup(name).summarize(result, {workDir,args,agentInfo:info})
      const extra = name === 'bma_report_build' ? await postprocessOverlays(root,workDir,result) : ''
      return {name, summary:summary + extra, result}
    },
    async close() {
      // Services already running when we connected belong to another session.
      await Promise.all([worker,control].map(async b => {
        if (b.child && b.child.exitCode === null && b.state()?.token === b.token) await b.stop()
      }))
    },
  }
}

async function main() {
  const [cmd, name, file] = process.argv.slice(2)
  if (!cmd || cmd === '--list') return [...registry.keys()]
  if (cmd === '--describe') {
    const {work_dir, ...parameters} = lookup(name).parameters
    return {...lookup(name), parameters}
  }
  const args = file ? JSON.parse(fs.readFileSync(file,'utf8').replace(/^\uFEFF/,'')) : {}
  if (cmd === '--check') return prepare(name,args)
  prepare(name,args)
  const session = cmd === '--workspace-here' ? openProject(currentProject,activeWorkspace()) : openProject(cmd)
  try {
    const output = await session.call(name,args)
    if (name === 'matlab_status' && !output.result.ok) process.exitCode = 1
    return output
  } finally {
    await session.close()
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main().then(value => console.log(JSON.stringify(value,null,2))).catch(err => {
    console.error(JSON.stringify({code:err.code || 'BMA_CLI', message:err.message, details:err.details}))
    process.exitCode = 1
  })
}
