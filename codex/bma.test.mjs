import {test} from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import path from 'node:path'
import {randomUUID} from 'node:crypto'
import {openProject, prepare} from './bma.mjs'
import {TOOL_SPECS} from '../bridge/lib/tools.js'
import {MatlabBridge, BmaRpcError} from '../bridge/lib/bridge-client.js'

test('new blind projects start from physical laws, BL-7 and BL-8 can be replayed', () => {
  const a={primary_path:'abstract.txt'}
  assert.equal(prepare('bma_blind_start',a).params.derive_first,true)
  assert.equal(prepare('bma_blind_start',a).params.first_principles,true)
  assert.equal(prepare('bma_blind_start',{...a,derive_first:true}).params.first_principles,true)
  assert.equal(prepare('bma_blind_start',{...a,first_principles:false}).params.derive_first,true)
  assert.equal(prepare('bma_blind_start',{...a,first_principles:false}).params.first_principles,false)
  assert.equal(prepare('bma_blind_start',{...a,derive_first:false}).params.first_principles,false)
  assert.throws(()=>prepare('bma_blind_start',{...a,derive_first:false,first_principles:true}))
  assert.equal(prepare('bma_blind_start',{...a,derive_first:false}).params.derive_first,false)
  assert.equal(a.derive_first,undefined)
  assert.equal(a.first_principles,undefined)
  const f = {schema:'bma.foundations.v1',symbols:[],principles:[]}
  const {params} = prepare('bma_blind_check',{run_dir:'r',action:'foundations',foundations_json:JSON.stringify(f)})
  assert.deepEqual(params.foundations,f)
})
test('all upstream tools map to existing RPC methods and match the original routing', () => {
  const read = p => fs.readFileSync(new URL('../'+p, import.meta.url),'utf8')
  const dispatch = read('matlab/+bma/+server/dispatch.m')
  const plugin = read('bridge/lib/index.js')
  const methods = plugin.split('const HEAVY_METHODS = new Set([')[1].split('])')[0]
  assert.equal(new Set(TOOL_SPECS.map(t=>t.name)).size,26)
  for(const t of TOOL_SPECS) {
    const args = {}
    for(const [k,v] of Object.entries(t.parameters)) {
      if(v.required) args[k] = k.endsWith('_json') ? '{}' : 'example'
    }
    if(t.name === 'bma_model_validate') args.spec_path = 'spec/examples/enzyme_mm.json'
    const request = prepare(t.name,args)
    assert.ok(dispatch.includes("case '"+request.method+"'"),t.name)
    assert.equal(request.target,methods.includes("'"+t.method+"'") ? 'worker':'control',t.name)
  }
})

test('reject workspace overrides, wrong parameter types and invalid JSON', () => {
  assert.throws(()=>openProject('../escape'))
  assert.throws(()=>prepare('matlab_status',{work_dir:'..'}))
  assert.throws(()=>prepare('bma_kb_get',{}))
  assert.throws(()=>prepare('bma_cancel',{hard:'false'}))
  assert.throws(()=>prepare('bma_model_validate',{spec_json:'{bad'}))
  assert.throws(()=>prepare('dev.eval',{}))
})

test('BL-7 derivation is passed as a structured object', () => {
  const raw = fs.readFileSync(new URL('../spec/examples/mechanism_derivation.json',import.meta.url),'utf8')
  const {params} = prepare('bma_blind_check',{run_dir:'.bma/runs/demo',action:'derivation',derivation_json:raw})
  assert.deepEqual(params.derivation,JSON.parse(raw))
})

test('license failure stops before worker startup and preserves its error code', async t => {
  const session = openProject('test-'+randomUUID())
  t.after(() => fs.rmSync(session.workDir,{recursive:true,force:true}))
  const starts = t.mock.method(MatlabBridge.prototype,'ensureServer',function() {
    return this.waitForReady()
  })
  t.mock.method(MatlabBridge.prototype,'waitForReady',async () => {
    throw new BmaRpcError('BMA_SERVER_EXITED','License Manager Error -15')
  })
  const {result,summary} = await session.call('matlab_status')
  assert.equal(result.ok,false)
  assert.equal(result.start_error.code,'BMA_LICENSE_ERROR')
  assert.equal(result.worker.skipped,true)
  assert.equal(starts.mock.callCount(),1)
  assert.match(summary,/已停止重试/)
})

test('file RPC with simulated control and worker servers, no MATLAB computation', async t => {
  const session = openProject('test-'+randomUUID())
  const seen = []
  t.after(async () => {
    await session.close()
    fs.rmSync(session.workDir,{recursive:true,force:true})
  })
  for(const role of ['server','worker/server']) {
    const folder = path.join(session.workDir,'.bma',role)
    const token = randomUUID()
    for (const sub of ['inbox','outbox']) fs.mkdirSync(path.join(folder,sub),{recursive:true})
    fs.writeFileSync(path.join(folder,'state.json'),JSON.stringify({pid:process.pid,token,heartbeat:new Date().toISOString()}))
    const poll = setInterval(()=>{
      for(const f of fs.readdirSync(path.join(folder,'inbox')).filter(f=>f.endsWith('.json'))) {
        const file = path.join(folder,'inbox',f)
        const req = JSON.parse(fs.readFileSync(file,'utf8'))
        fs.unlinkSync(file)
        assert.equal(req.schema,'bma.rpc.v1')
        assert.equal(req.token,token)
        assert.equal(req.work_dir,session.workDir)
        assert.equal(req.server_subdir,role)
        seen.push([role,req.method])
        fs.writeFileSync(path.join(folder,'outbox',f),JSON.stringify({id:req.id,ok:true,result:{mock:true}}))
      }
    },10)
    t.after(()=>clearInterval(poll))
  }
  assert.equal((await session.call('matlab_status')).result.ok,true)
  await session.call('bma_model_validate',{spec_path:'mock.json'})
  await session.call('bma_model_simulate',{spec_path:'mock.json'})
  assert.deepEqual(seen,[['server','server.info'],['worker/server','server.info'],
    ['server','spec.validate'],['worker/server','model.simulate']])
})
