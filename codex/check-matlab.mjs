// Live acceptance only. Never substitute offline test responses for MATLAB output.
import assert from 'node:assert/strict'
import fs from 'node:fs'
import path from 'node:path'
import {fileURLToPath} from 'node:url'
import {openProject} from './bma.mjs'
import {crc32,deflateSync} from 'node:zlib'

// Calibration grid for this acceptance test only. No literature or prior study inputs.
function gridPng() {
  const u32 = n => { const b = Buffer.alloc(4); b.writeUInt32BE(n); return b }
  const block = (name,data) => {
    const body = Buffer.concat([Buffer.from(name),data])
    return Buffer.concat([u32(data.length),body,u32(crc32(body))])
  }
  const w = 320, h = 220
  const rows = Buffer.alloc((w+1)*h,255)
  for (let y=0;y<h;y++) {
    const start = y*(w+1)
    rows[start] = 0
    for (let x=10; x<=310 && y>=10 && y<=210; x++) {
      if (x===10 || y===210) rows[start+1+x] = 48
      else if ((x-10)%50===0 || (y-10)%20===0) rows[start+1+x] = 218
    }
  }
  return Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),
    block('IHDR',Buffer.concat([u32(w),u32(h),Buffer.from([8,0,0,0,0])])),
    block('IDAT',deflateSync(rows)),block('IEND',Buffer.alloc(0))])
}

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

  if (fs.existsSync(path.join(root,'.venv','Scripts','python.exe'))) {
    const dir = path.resolve(s.workDir,run_dir)
    const report = path.join(dir,'report')
    const request = {spec_path,run_dir,title:'原图叠加验收 · 合成坐标网格'}
    const file = path.join(dir,'report_overlays.json')
    assert.equal(fs.existsSync(file),false)
    const plain = await s.call('bma_report_build',request)
    assert.equal(plain.result.figure_overlays,undefined)
    assert.equal(path.resolve(s.workDir,plain.result.report_html),path.join(report,'report.html'))
    assert.equal(fs.existsSync(path.join(report,'overlays.html')),false)
    fs.writeFileSync(path.join(dir,'grid.png'),gridPng(),{flag:'wx'})
    const panel = {title:'P(t)',source:'Synthetic QA grid',status:'qualitative',
      note:'合成网格仅供绘图测试，曲线取自本次 MATLAB 仿真。',image:'grid.png',size:[320,220],
      x:{unit:'s',pixels:[10,310],values:[0,60]},y:{y:{unit:'uM',pixels:[210,10],values:[0,10]}},
      layers:[{label:'P',kind:'curve',csv:path.relative(dir,csv),x:'time',y:'P',units:['s','uM']}]}
    fs.writeFileSync(file,JSON.stringify({schema:'bma.figureOverlays.v1',panels:[panel]}),{flag:'wx'})
    const built = await s.call('bma_report_build',request)
    const meta = built.result.figure_overlays
    assert.equal(meta?.status,'rendered',built.summary)
    assert.equal(meta.overlaid,1,built.summary)
    assert.ok(built.summary.includes('report_with_overlays.html'))
    const card = JSON.parse(fs.readFileSync(path.join(report,'overlay_card.json'),'utf8'))
    const samples = fs.readFileSync(csv,'utf8').trim().split(/\r?\n/).length - 1
    assert.equal(card.panels[0].layers[0].points,samples)
    assert.ok(samples>1)
    for (const f of ['report.html','overlays.html','report_with_overlays.html']) {
      const html = fs.readFileSync(path.join(report,f),'utf8')
      assert.equal(html.includes('id="bma-figure-comparison"'),f!=='report.html')
    }
    console.log('Live report overlays passed:',samples,'samples in',report)
  } else {
    console.log('[SKIP] Live figure overlays require the optional local Python environment')
  }
} catch (err) {
  console.error(err.message)
  process.exitCode = 1
} finally {
  await s.close()
}
