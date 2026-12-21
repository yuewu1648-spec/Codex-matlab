import fs from 'node:fs'
import path from 'node:path'
import {fileURLToPath} from 'node:url'

export const root = path.resolve(fileURLToPath(new URL('../',import.meta.url)))
export const currentProject = '当前工作区'
export const marker = '# BioModel-MATLAB workspace v1'
const legacy = path.resolve('E:/matlab系统建模')

function inside(base,target) {
  const rel = path.relative(base,target)
  return !path.isAbsolute(rel) && rel !== '..' && !rel.startsWith('..'+path.sep)
}

function checkPath(dir) {
  const s = fs.lstatSync(dir,{throwIfNoEntry:false})
  if (s?.isSymbolicLink()) throw Error('Linked workspace path: '+dir)
  return s
}

// The folder is chosen at installation / MCP launch, never by a tool argument.
export function externalRoot(dir,allowMissing=false) {
  if (!dir || !path.isAbsolute(dir)) throw Error('请指定研究文件夹的绝对路径。')
  const base = path.resolve(dir)
  if (base === path.parse(base).root) throw Error('请选择独立研究文件夹。')
  for (const home of [root,legacy]) {
    if (inside(home,base) || inside(base,home)) throw Error('研究目录与 Agent 安装目录必须分开。')
  }
  for (let p=base; p!==path.dirname(p); p=path.dirname(p)) {
    const s = checkPath(p)
    if (!s && allowMissing) continue
    if (!s?.isDirectory()) throw Error('找不到研究文件夹 '+p)
    if (path.relative(p,fs.realpathSync.native(p)) !== '') throw Error('请使用实际路径 '+p)
    break
  }
  return base
}

export function activeWorkspace(cwd=process.cwd()) {
  const base=externalRoot(cwd)
  checkPath(path.join(base,'.codex'))
  const file=path.join(base,'.codex','config.toml')
  const config=checkPath(file)?.isFile() ? fs.readFileSync(file,'utf8') : ''
  if (!config.startsWith(marker+'\n') && !config.startsWith(marker+'\r\n'))
    throw Error('请在 Codex 中直接打开已启用的研究文件夹。')
  return base
}

export function checkWorkspace(base,runDir) {
  const paths = ['.bma','.bma/runs','.bma/worker','.tmp','.tmp/worker-server']
  for (const role of ['server','worker/server']) {
    for (const name of ['', 'inbox','outbox','claims','done','server.lock','state.json','matlab-stdout.log'])
      paths.push(path.join('.bma',role,name))
  }
  for (const name of ['temp','home','matlab_pref']) paths.push('.tmp/'+name,'.tmp/worker-server/'+name)
  for (const name of paths) checkPath(path.join(base,name))
  if (runDir) {
    const runs=path.join(base,'.bma','runs')
    const abs=path.resolve(base,runDir)
    if (path.relative(runs,path.dirname(abs)) !== '' || /[\\/:]/.test(path.basename(abs))
        || runDir.split(/[\\/]/).includes('..')) throw Error('run_dir 必须指向当前工作区的 .bma/runs/<run_id>。')
    checkPath(abs)
    for (const name of ['literature','models','data','fits','figures','report','logs','artifacts','blind','run.json'])
      checkPath(path.join(abs,name))
  }
}
