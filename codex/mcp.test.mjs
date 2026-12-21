import {test} from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import path from 'node:path'
import {setTimeout as delay} from 'node:timers/promises'
import {createHost} from './mcp.mjs'
import {installFiles,planDesktop} from './desktop.mjs'
import {root} from './bma.mjs'

const rpc=(method,id,params={})=>({jsonrpc:'2.0',method,id,params})
async function connect(opts) {
  const host=createHost(opts)
  const init=await host.dispatch(rpc('initialize',0,{protocolVersion:'2025-06-18'}))
  assert.equal(init.result.protocolVersion,'2025-06-18')
  await host.dispatch(rpc('notifications/initialized'))
  const call=async (name,id,fields={})=>(await host.dispatch(rpc('tools/call',id,
    {name,arguments:{project:'试验A',...fields}}))).result
  return {host,call}
}

test('MCP discovery maps required fields and offers no generic MATLAB interpreter',async()=>{
  const {host}=await connect()
  const {result:{tools}}=await host.dispatch(rpc('tools/list',1))
  assert.equal(tools.length,26)
  for (const t of tools) {
    assert.equal(t.inputSchema.additionalProperties,false)
    assert.ok(t.inputSchema.required.includes('project'))
    assert.ok(!('work_dir' in t.inputSchema.properties))
    assert.ok(!t.name.includes('eval'))
  }
  const note=tools.find(t=>t.name==='bma_blind_note')
  assert.ok(tools.find(t=>t.name==='bma_blind_start').inputSchema.properties.first_principles)
  assert.ok(tools.find(t=>t.name==='bma_blind_check').inputSchema.properties.foundations_json)
  assert.deepEqual(note.inputSchema.required,['project','run_dir','reference_id','note_json'])
  assert.equal((await host.dispatch(rpc('tools/call',2,{name:'dev.eval'}))).error.code,-32602)
  await host.shutdown()
})

test('BL-9 supplies the snapshot id and expanded formulas without forwarding raw records',async()=>{
  const {host,call}=await connect({open:()=>({
    async call(){return {summary:'BL-9',result:{rules_version:'0.22.0',
      foundations:{sha256:'registered',gaps:0,notes:'private'},
      derivation_result:{expanded:[{target:'rate:r',expression:'k*x'}]},primary:{text:'sealed'}}}},
    async close(){}
  })})
  const {structuredContent:r}=await call('bma_blind_check',1,{action:'status',run_dir:'r'})
  assert.equal(r.rules_version,'0.22.0')
  assert.equal(r.foundations.sha256,'registered')
  assert.equal(r.derivation_result.expanded[0].expression,'k*x')
  assert.ok(!('primary' in r) && !('notes' in r.foundations))
  await host.shutdown()
})

test('offline and invalid requests never open a MATLAB session',async()=>{
  let opened=0
  const {call}=await connect({open:()=>{opened++; throw Error('unexpected startup')}})
  const check=await call('matlab_status',1,{offline:true})
  assert.equal(check.structuredContent.license_checked,false)
  assert.equal(check.structuredContent.matlab_started,false)
  for(const a of [{project:'../escape'},{work_dir:'E:/'},{project:'NUL'},{project:[]},{offline:'yes'}])
    assert.equal((await call('matlab_status',2,a)).isError,true)
  assert.equal((await call('bma_model_validate',3,{spec_json:'['})).isError,true)
  assert.equal(opened,0)
})

test('one connection reuses the project, isolates concurrent tasks, supports cancel and reaps idle sessions',async()=>{
  let opened=0, closed=0, cancelled=0
  const {promise,resolve}=Promise.withResolvers()
  const {host,call}=await connect({idleMs:40,open:project=>{
    opened++
    return {
      snapshot:()=>({worker:{busy:true}}),
      async call(name,args) {
        if (name==='bma_model_simulate') await promise
        if (name==='bma_cancel') {assert.equal(args.hard,false);cancelled++;resolve()}
        return {summary:project,result:{run_dir:'runs/x',private_data:'not for the model'}}
      },
      async close() {closed++}
    }
  }})
  const running=call('bma_model_simulate',1,{spec_path:'x.json'})
  assert.equal((await call('matlab_status',2)).structuredContent.worker.busy,true)
  assert.equal((await call('bma_kb_get',3,{id:'x'})).isError,true)
  const other=await call('bma_kb_get',4,{id:'x',project:'试验B'})
  assert.equal(other.structuredContent.project,'试验B')
  assert.ok(!JSON.stringify(other).includes('not for the model'))
  await host.dispatch(rpc('notifications/cancelled',undefined,{requestId:1}))
  await running
  assert.equal(cancelled,1)
  await call('bma_model_validate',5,{spec_path:'x.json'})
  assert.equal(opened,2)
  await delay(90)
  assert.equal(closed,2)
  await host.shutdown()
  assert.equal(closed,2)
})

test('desktop installer validates the entire file set before any writes, leaves conflicts untouched',t=>{
  const plan=planDesktop()
  assert.equal([...plan.keys()].filter(s=>s.endsWith('/SKILL.md')).length,5)
  assert.match(String(plan.get('.codex/config.toml')),/\[mcp_servers\.bma\]/)
  // Exercise installation semantics using ordinary temporary paths only.
  const base=path.join(root,'.tmp')
  fs.mkdirSync(base,{recursive:true})
  const dir=fs.mkdtempSync(path.join(base,'desktop-test-'))
  t.after(()=>fs.rmSync(dir,{recursive:true,force:true}))
  const fixture=new Map([['config.toml',Buffer.from('new')],['workflow.md',Buffer.from('v1')]])
  assert.equal(installFiles(dir,fixture),2)
  assert.equal(installFiles(dir,fixture),0)
  assert.throws(()=>installFiles(dir,new Map([['extra',Buffer.from('extra')],['workflow.md',Buffer.from('v2')]])),/differs/)
  assert.equal(fs.existsSync(path.join(dir,'extra')),false)
  assert.equal(fs.readFileSync(path.join(dir,'workflow.md'),'utf8'),'v1')
})

test('desktop setup preserves LF/CRLF variants and still refuses real changes before writing',t=>{
  const base=path.join(root,'.tmp')
  fs.mkdirSync(base,{recursive:true})
  const dir=fs.mkdtempSync(path.join(base,'desktop-eol-'))
  t.after(()=>fs.rmSync(dir,{recursive:true,force:true}))
  const skill='.agents/skills/example/SKILL.md'
  const config='.codex/config.toml'
  const local=new Map([
    [skill,Buffer.from('工作流\r\n正文\n')],
    [config,Buffer.from('[mcp_servers.bma]\ncommand = "node"\n')]
  ])
  const plan=new Map([
    [skill,Buffer.from('工作流\n正文\n')],
    [config,Buffer.from('[mcp_servers.bma]\r\ncommand = "node"\r\n')]
  ])
  assert.equal(installFiles(dir,local),2)
  assert.equal(installFiles(dir,plan),0)
  for (const changed of ['工作流\r\n正文 \r\n','工作流\r\n正文','工作流\r正文\n']) {
    const conflict=new Map([['extra.md',Buffer.from('extra')],...plan])
    conflict.set(skill,Buffer.from(changed))
    assert.throws(()=>installFiles(dir,conflict),/differs/)
    assert.equal(fs.existsSync(path.join(dir,'extra.md')),false)
  }
  for (const [rel,bytes] of local) assert.deepEqual(fs.readFileSync(path.join(dir,rel)),bytes)
})
