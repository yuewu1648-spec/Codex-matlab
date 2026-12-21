// Live MCP acceptance of the new-run defaults. Only synthetic inputs, no reveal.
import assert from 'node:assert/strict'
import fs from 'node:fs'
import path from 'node:path'
import {createHost} from './mcp.mjs'
import {projectDir,root} from './bma.mjs'

const project = '盲建推导验收'
const dir = projectDir(project)
const host = createHost()
let id = 0
let run_dir
async function call(name, fields={}) {
  const args = run_dir ? {project,run_dir,...fields} : {project,...fields}
  const reply = await host.dispatch({jsonrpc:'2.0',id:++id,method:'tools/call',
    params:{name,arguments:args}})
  const result = reply.result
  if (!result || result.isError) throw Error(reply.error?.message || result?.content?.[0]?.text)
  return result.structuredContent
}

try {
  await host.dispatch({jsonrpc:'2.0',id:++id,method:'initialize',params:{protocolVersion:'2025-06-18'}})
  await host.dispatch({jsonrpc:'2.0',method:'notifications/initialized'})
  const health = await call('matlab_status')
  console.log(health.summary)
  assert.ok(health.ok)
  assert.equal(path.resolve(health.work_dir),dir)
  const data = JSON.parse(fs.readFileSync(path.join(root,'spec','examples','physical_turnover.json'),'utf8'))
  const input = fs.mkdtempSync(path.join(dir,'synthetic-'))
  fs.mkdirSync(path.join(input,'refs'))
  fs.writeFileSync(path.join(input,'question.txt'), 'Synthetic turnover exercise\n\nAbstract\nWe ask how surface receptor abundance follows extracellular ligand over time and how loss changes after a step in occupancy.\n')
  const quote='rapid reversible binding of the ligand to a single class of receptors. Turnover was slow compared with equilibration.'
  fs.writeFileSync(path.join(input,'refs','example.txt'),'Synthetic reference\n\nAbstract\nWe observe '+quote+'\n')
  const start = await call('bma_blind_start',{primary_path:path.join(input,'question.txt'),
    references_dir:path.join(input,'refs'),abstract_fallback:false})
  assert.equal(start.rules_version,'0.22.0')
  run_dir=start.run_dir
  assert.ok(run_dir)
  console.log('BL-9 synthetic run:',path.resolve(dir,run_dir))
  await call('bma_blind_check',{action:'goal',goal_json:JSON.stringify(data.goal)})
  await call('bma_blind_note',{reference_id:'R1',note_json:JSON.stringify({
    depth:'full_text',claims:[{kind:'mechanism',claim:'合成例题给出快速可逆结合与较慢周转的相对关系。',quote,location:'Abstract'}],
    relevance:{question_link:'这条合成证据只给出时间尺度的相对次序，不能据此推出具体验证数据或内化机制。',modeling_use:'constraint'}
  })})
  const f = await call('bma_blind_check',{action:'foundations',foundations_json:JSON.stringify(data.foundations)})
  assert.ok(f.foundations.valid && f.foundations.gaps===0)
  data.derivation.foundation_sha256=f.foundations.sha256
  const d = await call('bma_blind_check',{action:'derivation',derivation_json:JSON.stringify(data.derivation)})
  const rate=d.derivation_result.expanded.find(x=>x.target==='rate:turn')
  assert.equal(rate.expression,data.spec.reactions[0].rate.expression)
  console.log('Derived:',path.resolve(dir,d.derivation_result.markdown_path))
  const v=await call('bma_model_validate',{spec_json:JSON.stringify(data.spec)})
  assert.ok(v.valid && v.spec_path,v.summary)
  const sim=await call('bma_model_simulate',{spec_path:v.spec_path})
  const csv=path.resolve(dir,sim.timeseries_path)
  assert.ok(csv.startsWith(path.resolve(dir,run_dir)+path.sep))
  const lines=fs.readFileSync(csv,'utf8').trim().split(/\r?\n/)
  const column=lines[0].split(',').indexOf('R')
  assert.ok(column>0,lines[0])
  const values=lines.slice(1).map(line=>line.split(',').map(Number))
  const error=Math.max(...values.map(row=>Math.abs(row[column]-(1+Math.exp(-2*row[0])))))
  console.log('Samples:',values.length,'Maximum absolute error:',error,'CSV:',csv)
  assert.ok(values.length>1 && error<1e-4)
  const status=await call('bma_blind_check',{action:'status'})
  assert.equal(status.can_stop,false)
  console.log('PASS synthetic MCP derivation and ODE. No scientific validation or reveal requested.')
} finally {
  await host.shutdown()
}
