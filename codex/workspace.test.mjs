import {test} from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import {installWorkspace,planWorkspace} from './workspace.mjs'
import {root,activeWorkspace,currentProject,externalRoot} from './workspace-paths.mjs'
import {createHost} from './mcp.mjs'
import {projectDir,openProject} from './bma.mjs'
import {MatlabBridge} from '../bridge/lib/bridge-client.js'

function fixture(t) {
  const temp=fs.mkdtempSync(path.join(os.tmpdir(),'bma-workspaces-'))
  t.after(()=>{
    assert.equal(path.dirname(temp),os.tmpdir())
    assert.ok(path.basename(temp).startsWith('bma-workspaces-'))
    fs.rmSync(temp,{recursive:true,force:true})
  })
  return [path.join(temp,'目录 一'),path.join(temp,'目录 二')]
}

test('one local definition and five pointers, no code copied or existing files changed',t=>{
  const [a,b]=fixture(t)
  fs.mkdirSync(a)
  fs.writeFileSync(path.join(a,'资料.txt'),'existing data')
  fs.writeFileSync(path.join(a,'AGENTS.md'),'existing instructions')
  assert.throws(()=>activeWorkspace(a))
  assert.equal(installWorkspace(a).count,6)
  assert.equal(installWorkspace(a).count,0)
  assert.equal(activeWorkspace(a),a)
  assert.equal(fs.readFileSync(path.join(a,'资料.txt'),'utf8'),'existing data')
  assert.equal(fs.readFileSync(path.join(a,'AGENTS.md'),'utf8'),'existing instructions')
  const config=String(planWorkspace().get('.codex/config.toml'))
  assert.ok(config.includes('--workspace-here') && !config.includes('cwd ='))
  fs.mkdirSync(path.join(b,'.codex'),{recursive:true})
  fs.writeFileSync(path.join(b,'.codex','config.toml'),'user settings')
  assert.throws(()=>installWorkspace(b),/differs/)
  assert.equal(fs.existsSync(path.join(b,'.agents')),false)
  assert.equal(fs.readFileSync(path.join(b,'.codex','config.toml'),'utf8'),'user settings')
  for (const p of [root,path.dirname(root),path.join(root,'projects','x'),path.resolve('E:/matlab系统建模')])
    assert.throws(()=>externalRoot(p,true))
})

test('wrong project, redirected paths, foreign runs and old servers fail before opening MATLAB',async t=>{
  const [a,b]=fixture(t)
  for (const p of [a,b]) installWorkspace(p)
  const host=createHost({workspace:a,open(){assert.fail('unexpected open')}})
  t.after(()=>host.shutdown())
  const send=(id,method,params={})=>host.dispatch({jsonrpc:'2.0',id,method,params}).then(m=>m.result)
  await send(0,'initialize')
  const {tools}=await send(1,'tools/list')
  for (const tool of tools) assert.deepEqual(tool.inputSchema.properties.project.enum,[currentProject])
  const call=fields=>send(2,'tools/call',{name:'bma_model_validate',
    arguments:{project:currentProject,spec_path:'x',...fields}})
  for (const fields of [{project:'另一个'},{work_dir:b},{run_dir:path.join(b,'.bma','runs','r')},
      {run_dir:'../outside'},{run_dir:'.bma/runs/../server'},{run_dir:'.bma/runs'}]) {
    const result=await call(fields)
    assert.equal(result.isError,true)
    assert.doesNotMatch(result.content[0].text,/unexpected open/)
  }
  for (const p of [a,b]) assert.equal(fs.existsSync(path.join(p,'.bma')),false)
  const run=path.join(a,'.bma','runs','r')
  assert.equal(projectDir(currentProject,a,run),a)
  fs.mkdirSync(path.dirname(run),{recursive:true})
  fs.symlinkSync(b,run,'junction')
  assert.throws(()=>projectDir(currentProject,a,'.bma/runs/r'),/Linked/)
  const state=path.join(a,'.bma','worker','server','state.json')
  fs.mkdirSync(path.dirname(state),{recursive:true})
  fs.writeFileSync(state,JSON.stringify({work_dir:b,project_root:root,server_subdir:'worker/server'}))
  assert.throws(()=>openProject(currentProject,a),/其他目录/)
})

test('control and worker use distinct research trees with a shared code base (mock dispatch)',async t=>{
  const [a,b]=fixture(t)
  const seen=[]
  t.mock.method(MatlabBridge.prototype,'call',async function(method,params) {
    assert.equal(this.projectRoot,root)
    assert.equal(this.serverDir,path.join(this.workDir,'.bma',this.serverSubdir))
    const tmp=this.serverSubdir==='server' ? '.tmp' : '.tmp/worker-server'
    assert.equal(this.runtimeRoot,path.join(this.workDir,tmp))
    const run=path.join(this.workDir,params.run_dir)
    fs.mkdirSync(run,{recursive:true})
    fs.writeFileSync(path.join(run,method),this.workDir)
    seen.push([this.workDir,this.serverSubdir])
    return {result:{mock:true}}
  })
  for (const folder of [a,b]) {
    installWorkspace(folder)
    const session=openProject(currentProject,activeWorkspace(folder))
    try {
      for (const name of ['bma_model_validate','bma_model_simulate'])
        await session.call(name,{spec_path:'mock.json',run_dir:'.bma/runs/same'})
    } finally {await session.close()}
  }
  assert.deepEqual(seen,[[a,'server'],[a,'worker/server'],[b,'server'],[b,'worker/server']])
  for (const p of [a,b]) for (const file of ['spec.validate','model.simulate'])
    assert.equal(fs.readFileSync(path.join(p,'.bma','runs','same',file),'utf8'),p)
})

test('workspace setup and discovery accept Windows line endings but require the exact marker',t=>{
  const [dir]=fixture(t)
  assert.equal(installWorkspace(dir).count,6)
  const originals=new Map()
  for (const rel of planWorkspace().keys()) {
    const file=path.join(dir,rel)
    const bytes=Buffer.from(fs.readFileSync(file,'utf8').replace(/\r?\n/g,'\r\n'))
    fs.writeFileSync(file,bytes)
    originals.set(file,bytes)
  }
  assert.equal(activeWorkspace(dir),dir)
  assert.equal(installWorkspace(dir).count,0)
  for (const [file,bytes] of originals) assert.deepEqual(fs.readFileSync(file),bytes)
  const file=path.join(dir,'.codex','config.toml')
  const config=originals.get(file).toString()
  for (const firstBreak of [' extra\r\n','\r','']) {
    fs.writeFileSync(file,config.replace('\r\n',firstBreak))
    assert.throws(()=>activeWorkspace(dir),/已启用/)
  }
})
