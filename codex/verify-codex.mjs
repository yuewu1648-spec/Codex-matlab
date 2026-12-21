// Test with the installed Codex MCP client. Only an explicit live check starts MATLAB.
import assert from 'node:assert/strict'
import {spawn} from 'node:child_process'
import {createInterface} from 'node:readline'
import fs from 'node:fs'
import path from 'node:path'
import {cliArgs,findCodex} from './launch.mjs'
import os from 'node:os'
import {root,currentProject} from './workspace-paths.mjs'
import {installWorkspace} from './workspace.mjs'
import {TOOL_SPECS} from '../bridge/lib/tools.js'

export async function verifyCodex(live=false,external=false) {
  if (live && external) throw Error('The disposable workspace check is offline only.')
  const cli = findCodex()
  const base = external ? os.tmpdir() : path.join(root,'.tmp')
  fs.mkdirSync(base,{recursive:true})
  const temp = fs.mkdtempSync(path.join(base,'codex-test-'))
  const home = path.join(temp,'home')
  fs.mkdirSync(home)
  const cwd = external ? path.join(temp,'研究 测试') : root
  const other = path.join(temp,'另一项研究')
  if (external) {
    for (const p of [cwd,other]) installWorkspace(p)
    // Use both checkout conventions in the real Codex client.
    const config=path.join(other,'.codex','config.toml')
    fs.writeFileSync(config,fs.readFileSync(config,'utf8').replace(/\r?\n/g,'\r\n'))
    assert.equal(installWorkspace(other).count,0)
    // Trust only these two empty test projects in the disposable config.
    const projects=[cwd,other].map(p=>'[projects.'+JSON.stringify(p)+']\ntrust_level="trusted"\n')
    fs.writeFileSync(path.join(home,'config.toml'),projects.join('\n'))
  }
  const launchArgs = external ? ['-C',cwd] : cliArgs
  const child = spawn(cli,[...launchArgs,'app-server'],{cwd:root,windowsHide:true,
    env:{...process.env,CODEX_HOME:home,RUST_LOG:'error'},stdio:['pipe','pipe','pipe']})
  const pending = new Map()
  let next=0, logs=''
  child.stderr.on('data',data=>{logs=(logs+data).slice(-1000)})
  const done = new Promise(resolve=>child.once('close',resolve))
  const rejectAll = err=>{for (const req of pending.values()) req.reject(err)}
  child.once('error',rejectAll)
  child.stdin.on('error',rejectAll)
  child.once('close',()=>rejectAll(Error('Codex closed: '+logs)))
  const send = msg=>child.stdin.write(JSON.stringify({...msg,jsonrpc:'2.0'})+'\n')
  createInterface({input:child.stdout}).on('line',line=>{
    const msg=JSON.parse(line)
    if (msg.method) {
      if (msg.id != null) send({id:msg.id,error:{code:-32601,message:'Unsupported test client request'}})
      return
    }
    const req=pending.get(msg.id)
    if (!req) return
    if (msg.error) req.reject(Error(msg.error.message))
    else req.resolve(msg.result)
  })
  function call(method,params,timeoutMs=25000) {
    const id=++next
    const timeout = setTimeout(()=>pending.get(id)?.reject(Error('Codex timed out: '+method)),timeoutMs)
    return new Promise((resolve,reject)=>{
      pending.set(id,{resolve,reject})
      send({method,id,params})
    }).finally(()=>{clearTimeout(timeout);pending.delete(id)})
  }
  try {
    await call('initialize',{clientInfo:{name:'bma_check',version:'1.0'}})
    send({method:'initialized'})
    const {thread} = await call('thread/start',{cwd,ephemeral:true})
    if (external) {
      const skills=await call('skills/list',{cwds:[cwd],forceReload:true})
      const names=skills.data[0].skills.filter(s=>s.scope==='repo' && s.enabled).map(s=>s.name)
      assert.deepEqual(names.sort(),fs.readdirSync(path.join(root,'bridge','skills')).sort())
      console.log('External workspace: '+names.length+' project workflows')
    }
    const {data}=await call('mcpServerStatus/list',{serverName:'bma',threadId:thread.id})
    const bma=data.find(s=>s.name==='bma')
    assert.ok(bma && !bma.toolsError,bma?.toolsError || 'Missing Codex MCP server bma')
    assert.deepEqual(Object.keys(bma.tools).sort(),TOOL_SPECS.map(t=>t.name).sort())
    console.log('Codex MCP discovery: '+Object.keys(bma.tools).length+' tools')
    const check = await call('mcpServer/tool/call',{threadId:thread.id,server:'bma',
      tool:'matlab_status',arguments:{project:external ? currentProject : '接入检查',offline:true}})
    assert.ok(!check.isError,check.content?.[0]?.text)
    const result = check.structuredContent ?? JSON.parse(check.content[0].text)
    assert.equal(result.mode,'offline')
    assert.equal(result.work_dir,external ? cwd : path.join(root,'projects','接入检查'))
    assert.equal(result.license_checked,false)
    console.log('Codex → bma → matlab_status (offline): OK',JSON.stringify(result))
    if (external) {
      const second=await call('thread/start',{cwd:other,ephemeral:true})
      for (const [id,expected] of [[second.thread.id,other],[thread.id,cwd]]) {
        const reply=await call('mcpServer/tool/call',{threadId:id,server:'bma',
          tool:'matlab_status',arguments:{project:currentProject,offline:true}})
        assert.equal(reply.structuredContent?.work_dir,expected,reply.content?.[0]?.text)
        assert.deepEqual(fs.readdirSync(expected).sort(),['.agents','.codex'])
      }
      console.log('Two Codex workspaces: A → B → A isolated, no MATLAB files created')
    }
    if (live) {
      const online = await call('mcpServer/tool/call',{threadId:thread.id,server:'bma',
        tool:'matlab_status',arguments:{project:'handoff-check'}},700000)
      if (online.isError || !online.structuredContent?.ok) throw Error(online.content?.[0]?.text || 'MATLAB unavailable')
      console.log(online.content[0].text)
    }
  } finally {
    child.stdin.end()
    const timer=setTimeout(()=>child.kill(),3500)
    await done
    clearTimeout(timer)
    if (path.dirname(temp)===base && path.basename(temp).startsWith('codex-test-')) {
      fs.rmSync(temp,{recursive:true,force:true,maxRetries:3})
    }
  }
}
