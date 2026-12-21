// Codex stdio adapter. File RPC and all computational semantics stay in the backend.
import fs from 'node:fs'
import path from 'node:path'
import {createInterface} from 'node:readline'
import {fileURLToPath} from 'node:url'
import {openProject, prepare, projectDir, root} from './bma.mjs'
import {currentProject,activeWorkspace} from './workspace-paths.mjs'
import {TOOL_SPECS} from '../bridge/lib/tools.js'
import {readAgentVersion} from '../bridge/lib/version.js'

const version = readAgentVersion(root).agentVersion
const protocols = ['2025-11-25','2025-06-18','2025-03-26','2024-11-05']
const projectTools = TOOL_SPECS.map(({name,description,parameters}) => {
  const properties = {project:{type:'string',minLength:1,maxLength:100,
    description:'研究项目名，仅使用字母、汉字、数字、下划线、连字符。同一任务保持不变。work_dir 固定在 E:/GPT/projects/<project>。'}}
  const required = ['project']
  for (const [key,field] of Object.entries(parameters)) {
    if (key === 'work_dir') continue
    properties[key] = {type:field.type,description:field.description}
    if (field.required) required.push(key)
  }
  if (name === 'matlab_status') {
    properties.offline = {type:'boolean',description:'仅检查 Codex 工具、版本和程序路径。不会启动 MATLAB，不能替代 G0。'}
    description = 'Check the Codex project and MATLAB control/worker health. Default starts MATLAB. Set offline=true for a local installation check without testing the license.'
  }
  if (name === 'bma_cancel') description = 'Cancel this project’s active request in this Codex connection. A hard cancellation can lose partial work. Do not use it to retry license failures.'
  return {name,description,inputSchema:{type:'object',properties,required,additionalProperties:false}}
})

function failure(message,code) {
  return {isError:true,content:[{type:'text',text:(code ? code+': ' : '') + message}]}
}

function offlineStatus(workDir) {
  const exe = process.env.BMA_MATLAB_EXE || 'C:/Program Files/MATLAB/R2024a/bin/matlab.exe'
  const facts = {host:'Codex',agent_version:version,tools:projectTools.length,project_root:root,
    work_dir:workDir,matlab_exe_found:fs.existsSync(exe),matlab_started:false,
    license_checked:false,mode:'offline'}
  return {content:[{type:'text',text:JSON.stringify(facts)}],structuredContent:facts}
}

function idleDelay() {
  const seconds = Number(process.env.BMA_IDLE_SHUTDOWN_SECONDS || 300)
  return Number.isFinite(seconds) && seconds >= 0 ? Math.min(seconds,3600)*1000 : 300000
}

export function createHost({open=openProject,idleMs=idleDelay(),workspace=null}={}) {
  const tools = workspace === null ? projectTools : structuredClone(projectTools)
  if (workspace !== null) {
    projectDir(currentProject,workspace)
    for (const tool of tools) tool.inputSchema.properties.project = {
      type:'string',enum:[currentProject],description:'固定传“当前工作区”。所有结果写入本研究文件夹。'
    }
  }
  const instructions = workspace === null
    ? 'Use one project name throughout. Before computation check matlab_status online. For blind tasks call bma_blind_start before opening the primary paper. Follow AGENTS.md.'
    : '生物系统建模。默认中文。所有 bma 调用传 project="当前工作区"，不传 work_dir。仅在 '+workspace+
      ' 内写入，复用本目录的 run_dir。源码与规范在 '+root+
      '，按该目录 AGENTS.md 的独立工作区规则执行。先离线核对 work_dir 与会话目录一致，计算前在线检查 matlab_status，许可失败即停。盲建模必须先执行 bma_blind_start 再打开主文献。'
  const sessions = new Map()
  const inflight = new Map()
  let initialized = false

  async function close(key,entry) {
    clearTimeout(entry.timer)
    if (!entry.closing) entry.closing = entry.session.close().finally(()=>{
      if (sessions.get(key) === entry) sessions.delete(key)
    })
    return entry.closing
  }
  async function invoke(id, params) {
    const {name,arguments:args} = params
    if (!args || typeof args !== 'object' || Array.isArray(args)) return failure('Expected arguments with project')
    const {project, ...fields} = args
    const workDir = projectDir(project,workspace,fields.run_dir)
    if (name === 'matlab_status' && Object.hasOwn(fields,'offline')) {
      const flag = fields.offline
      if (typeof flag !== 'boolean') throw Error('Wrong type: offline')
      delete fields.offline
      prepare(name,fields)
      if (flag) return offlineStatus(workDir)
    }
    prepare(name,fields)
    const key = workDir.toLowerCase()
    while (sessions.get(key)?.closing) await sessions.get(key).closing
    let entry = sessions.get(key)
    if (!entry && name === 'bma_cancel') return {content:[{type:'text',text:'No active request for this project.'}]}
    if (!entry) {
      entry = {session:open(project,workspace),active:0,timer:null,closing:null}
      sessions.set(key,entry)
    }
    // A snapshot must neither launch new processes nor enqueue another ping.
    if (entry.active && name === 'matlab_status') {
      const snapshot = entry.session.snapshot()
      const facts = {project,mode:'busy_snapshot',license_checked:false,...snapshot}
      return {content:[{type:'text',text:JSON.stringify(facts)}],structuredContent:facts}
    }
    // Never mix two requests that may update the same run. Cancellation must not queue.
    if (entry.active && name !== 'bma_cancel') return failure('Project already has an active request. Wait for it or use bma_cancel.','BMA_BUSY')
    clearTimeout(entry.timer)
    entry.active++
    if (name !== 'bma_cancel') inflight.set(id,entry)
    try {
      const {summary,result} = await entry.session.call(name,fields)
      const failed = (name === 'matlab_status' && !result.ok) || result.ok === false && result.valid === undefined
      // Keep large tables, numerical series and sealed material out of the chat.
      // Use the same model-facing summaries as the original tool definitions.
      const details = {project,work_dir:workDir,summary}
      for (const field of ['run_dir','spec_path','valid','can_stop','report_path','timeseries_path','protocol_path','ok']) {
        if (Object.hasOwn(result,field)) details[field] = result[field]
      }
      if (name === 'bma_blind_start' || name === 'bma_blind_check') {
        details.rules_version = result.rules_version
        if (result.foundations) {
          const {valid,revision,sha256,gaps,path,markdown_path,error} = result.foundations
          details.foundations = {valid,revision,sha256,gaps,path,markdown_path,error}
          const derivation = result.derivation_result
          if (derivation) {
            const {revision,path,markdown_path,stats,expanded} = derivation
            details.derivation_result = {revision,path,markdown_path,stats,expanded}
          }
        }
      }
      // Only return the compact overlay status and paths, never input series or images.
      if (name === 'bma_report_build' && result.figure_overlays) {
        const {status,panels,overlaid,files,warnings} = result.figure_overlays
        details.figure_overlays = {status,warning_count:warnings?.length ?? 0}
        if (status === 'rendered') Object.assign(details.figure_overlays,{panels,overlaid,files})
      }
      const paths = [result.run_dir,result.spec_path,result.timeseries_path].filter(p=>p && !summary.includes(p))
      return {isError:failed,content:[{type:'text',text:[summary,...paths].join('\n')}],structuredContent:details}
    } finally {
      inflight.delete(id)
      entry.active--
      if (!entry.active && !entry.closing && idleMs > 0) {
        entry.timer = setTimeout(()=>close(key,entry).catch(e=>console.error(e.message)),idleMs)
        entry.timer.unref()
      }
    }
  }

  return {
    async dispatch(msg) {
      const id = msg?.id ?? null
      const error = (code,message)=>({jsonrpc:'2.0',id,error:{code,message}})
      const reply = result=>({jsonrpc:'2.0',id,result})
      if (msg?.jsonrpc !== '2.0' || typeof msg.method !== 'string') return error(-32600,'Invalid Request')
      const params = msg.params ?? {}
      if (id === null) {
        if (msg.method === 'notifications/cancelled') {
          const entry = inflight.get(params.requestId)
          if (entry) await entry.session.call('bma_cancel',{hard:false})
        }
        return
      }
      if (msg.method === 'initialize') {
        initialized = true
        return reply({protocolVersion:protocols.includes(params.protocolVersion) ? params.protocolVersion : protocols[0],
          capabilities:{tools:{listChanged:false}},serverInfo:{name:'bma',version},
          instructions})
      }
      if (msg.method === 'ping') return reply({})
      if (!initialized) return error(-32002,'Not initialized')
      if (msg.method === 'tools/list') return reply({tools})
      if (msg.method !== 'tools/call') return error(-32601,'Method not found')
      if (!tools.some(t=>t.name === params.name)) return error(-32602,'Unknown tool')
      if (inflight.has(id)) return error(-32600,'Duplicate request ID')
      try { return reply(await invoke(id,params)) }
      catch (e) { return reply(failure(e.message,e.code)) }
    },
    async shutdown() {
      await Promise.allSettled([...new Set(inflight.values())].map(e=>e.session.call('bma_cancel',{hard:false})))
      await Promise.allSettled([...sessions].map(([key,entry])=>close(key,entry)))
    }
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const args=process.argv.slice(2)
  if (args.length && (args.length !== 1 || args[0] !== '--workspace-here')) throw Error('Invalid MCP launch arguments')
  const host = createHost({workspace:args.length ? activeWorkspace() : null})
  const lines = createInterface({input:process.stdin,crlfDelay:Infinity})
  const send = obj=>{ if (obj) process.stdout.write(JSON.stringify(obj)+'\n') }
  lines.on('line',line=>{
    if (!line.trim()) return
    let msg
    try { msg = JSON.parse(line) } catch {
      send({jsonrpc:'2.0',id:null,error:{code:-32700,message:'Parse error'}})
      return
    }
    host.dispatch(msg).then(send).catch(err=>{
      if (msg?.id != null) send({jsonrpc:'2.0',id:msg.id,error:{code:-32603,message:err.message}})
      else console.error(err.message)
    })
  })
  lines.once('close',()=>host.shutdown().catch(e=>console.error(e.message)))
  process.once('SIGTERM',()=>{ lines.close(); process.stdin.pause() })
}
