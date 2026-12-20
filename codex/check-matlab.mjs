// Live acceptance only. Never substitute offline test responses for MATLAB output.
import assert from 'node:assert/strict'
import fs from 'node:fs'
import path from 'node:path'
import {fileURLToPath} from 'node:url'
import {openProject} from './bma.mjs'

const s = openProject('handoff-check')
const root = fileURLToPath(new URL('../',import.meta.url))
const args = JSON.parse(fs.readFileSync(new URL('./example-validate.json',import.meta.url),'utf8'))
try {
  const state = await s.call('matlab_status')
  if (!state.result.ok) throw Error(state.summary)
  for (const server of [state.result,state.result.worker]) {
    assert.equal(path.resolve(server.project_root),path.resolve(root))
    assert.equal(path.resolve(server.work_dir),s.workDir)
    assert.equal(server.workspace_writable,true)
  }
  const validation = await s.call('bma_model_validate',args)
  console.log(validation.summary)
  const {valid,run_dir,spec_path} = validation.result
  assert.equal(valid,true)
  assert.ok(run_dir && spec_path)
  const sim = await s.call('bma_model_simulate',{spec_path,run_dir})
  console.log(sim.summary)
  const {final,time,timeseries_path} = sim.result
  assert.equal(time.t1,60)
  assert.ok([final.E,final.S,final.ES,final.P].every(Number.isFinite))
  assert.ok(final.P > 0)
  assert.ok(Math.abs(final.E + final.ES - 1) < 1e-5)
  assert.ok(Math.abs(final.S + final.ES + final.P - 10) < 1e-5)
  const csv = path.resolve(s.workDir,timeseries_path)
  assert.ok(csv.startsWith(path.resolve(s.workDir,run_dir) + path.sep))
  assert.ok(fs.statSync(csv).size > 0)
  console.log('MATLAB smoke test passed:',csv)
} catch (err) {
  console.error(err.message)
  process.exitCode = 1
} finally {
  await s.close()
}
