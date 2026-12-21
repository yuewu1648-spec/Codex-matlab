// No article, prior run, server, or MATLAB required.
import {test} from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import path from 'node:path'
import {fileURLToPath} from 'node:url'
import {postprocessOverlays} from './overlay-hook.mjs'
import {createHost} from './mcp.mjs'
import {tmpdir} from 'node:os'

const root = fileURLToPath(new URL('../', import.meta.url))
test('no manifest or unsuccessful report -> no changes', async () => {
  for (const result of [{}, {report_html:'.bma/runs/r-test/report/report.html',ok:false},
      {report_html:'unknown/report.html'}, {report_html:'missing/.bma/runs/r-test/report/report.html'}]) {
    const copy = {...result}
    assert.equal(await postprocessOverlays(root,process.cwd(),result),'')
    assert.deepEqual(result,copy)
  }
})

test('MCP only exposes current overlay status and paths, never raw warnings', async t => {
  let overlay
  const host = createHost({open:()=>({
    call:async()=>({summary:'report',result:overlay ? {figure_overlays:overlay} : {}}),
    close:async()=>{}
  })})
  t.after(()=>host.shutdown())
  const rpc=(method,id,params={})=>host.dispatch({jsonrpc:'2.0',method,id,params})
  await rpc('initialize',0,{protocolVersion:'2025-06-18'})
  await rpc('notifications/initialized')
  const build = async id=>(await rpc('tools/call',id,{name:'bma_report_build',
    arguments:{project:'overlay-test',title:'test',spec_path:'spec.json'}})).result.structuredContent
  assert.equal((await build(1)).figure_overlays,undefined)
  overlay = {status:'rendered',panels:2,overlaid:1,files:['report/overlays.html'],warnings:['internal data']}
  assert.deepEqual((await build(2)).figure_overlays,{status:'rendered',panels:2,overlaid:1,
    files:['report/overlays.html'],warning_count:1})
  overlay = {status:'skipped',warnings:['sealed'],files:['stale']}
  assert.deepEqual((await build(3)).figure_overlays,{status:'skipped',warning_count:1})
})

test('a sealed run stops before parsing its manifest and preserves the base', async t => {
  if (!fs.existsSync(path.join(root,'.venv','Scripts','python.exe'))) return t.skip('no local Python')
  const tmp = fs.realpathSync(tmpdir())
  const wd = fs.mkdtempSync(path.join(tmp,'overlay-test-'))
  t.after(()=>{
    assert.equal(path.dirname(fs.realpathSync(wd)),tmp)
    assert.ok(path.basename(wd).startsWith('overlay-test-'))
    fs.rmSync(wd,{recursive:true})
  })
  const dir = path.join(wd,'.bma','runs','r-test')
  for (const name of ['blind','report']) fs.mkdirSync(path.join(dir,name),{recursive:true})
  fs.writeFileSync(path.join(dir,'run.json'),JSON.stringify({work_dir:wd,run_id:'r-test'}))
  fs.writeFileSync(path.join(dir,'blind','protocol.json'),JSON.stringify({status:'sealed',guard:{sealed:true}}))
  fs.writeFileSync(path.join(dir,'report_overlays.json'),'deliberately invalid JSON')
  const html = path.join(dir,'report','report.html')
  fs.writeFileSync(html,'preserved')
  const result = {report_html:html}
  assert.match(await postprocessOverlays(root,wd,result),/尚未解封/)
  assert.equal(result.figure_overlays.status,'skipped')
  assert.equal(fs.readFileSync(html,'utf8'),'preserved')
  assert.deepEqual(fs.readdirSync(path.dirname(html)),['report.html'])
})
