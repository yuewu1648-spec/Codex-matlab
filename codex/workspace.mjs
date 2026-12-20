// Project-local desktop setup. No copies of the MATLAB backend or research data.
import fs from 'node:fs'
import path from 'node:path'
import {fileURLToPath} from 'node:url'
import {installFiles} from './desktop.mjs'
import {settings} from './launch.mjs'
import {root,marker,externalRoot,checkWorkspace} from './workspace-paths.mjs'

export const defaultWorkspace = 'E:\\workspace\\生物系统建模'

export function planWorkspace() {
  // Leave cwd up to Codex. The MCP checks the marker in its actual launch directory.
  const {cwd,...config}=settings
  config.args=JSON.stringify([...JSON.parse(config.args),'--workspace-here'])
  const toml=[marker,'[mcp_servers.bma]',...Object.entries(config).map(([k,v])=>k+' = '+v),''].join('\n')
  const files=new Map([['.codex/config.toml',Buffer.from(toml)]])
  const source=path.join(root,'bridge','skills')
  for (const name of fs.readdirSync(source)) {
    const file=path.join(source,name,'SKILL.md')
    if (!fs.existsSync(file)) continue
    const meta=fs.readFileSync(file,'utf8').match(/^---\r?\n[\s\S]+?\r?\n---\r?\n/)
    if (!meta) throw Error('缺少工作规范头部 '+file)
    const instructions=meta[0]+'\n本目录是独立研究工作区。所有 bma 调用固定传 project="当前工作区"，不传 work_dir。'+
      '先离线核对 work_dir 与本目录一致，再按需在线检查 MATLAB。仅在本目录写入，沿用本目录的 run_dir。\n\n'+
      '先读 '+path.join(root,'AGENTS.md')+' 的独立工作区约定及 '+file+'。其中的 references 相对于原规范所在目录。'+
      '忽略原规范中安装目录下 projects/<project> 的路径约定。盲建模在打开主文献前先封印。\n'
    files.set('.agents/skills/'+name+'/SKILL.md',Buffer.from(instructions))
  }
  return files
}

export function installWorkspace(dir) {
  const base=externalRoot(dir,true)
  const files=planWorkspace()
  fs.mkdirSync(base,{recursive:true})
  externalRoot(base)
  checkWorkspace(base)
  const count=installFiles(base,files)
  return {base,count}
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    if (process.argv.length>3) throw Error('每次只能指定一个研究文件夹。')
    const {base,count}=installWorkspace(process.argv[2] || defaultWorkspace)
    console.log('已启用独立工作区，新增 '+count+' 个配置文件。')
    console.log('请在 Codex 桌面版中打开此文件夹并新建会话：\n'+base)
    console.log('首次可发送“请离线核对 bma 当前工作区和工具数，不启动 MATLAB”。')
  } catch (err) {
    console.error('工作区未启用。'+err.message)
    process.exitCode=1
  }
}
