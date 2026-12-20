// Optional desktop setup, run by the project owner. Never change user-wide settings or trust.
import fs from 'node:fs'
import path from 'node:path'
import {fileURLToPath} from 'node:url'
import {root} from './bma.mjs'
import {toml} from './launch.mjs'

export function planDesktop() {
  const source = path.join(root,'bridge','skills')
  const files = new Map([['.codex/config.toml',Buffer.from(toml)]])
  for (const rel of fs.readdirSync(source,{recursive:true})) {
    if (rel.endsWith('.md')) files.set('.agents/skills/'+rel.replaceAll('\\','/'),fs.readFileSync(path.join(source,rel)))
  }
  return files
}

export function installFiles(base,files) {
  const missing = []
  for (const [rel,bytes] of files) {
    const file = path.resolve(base,rel)
    if (!file.startsWith(path.resolve(base)+path.sep)) throw Error('Unexpected destination: '+rel)
    let part=base
    for (const name of rel.split('/')) {
      part=path.join(part,name)
      if (fs.lstatSync(part,{throwIfNoEntry:false})?.isSymbolicLink()) throw Error('Linked path: '+part)
    }
    if (!fs.existsSync(file)) missing.push([file,bytes])
    else if (!fs.readFileSync(file).equals(bytes)) throw Error('Existing file differs, nothing written: '+file)
  }
  for (const [file,bytes] of missing) {
    fs.mkdirSync(path.dirname(file),{recursive:true})
    fs.writeFileSync(file,bytes,{flag:'wx'})
  }
  return missing.length
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    const files=planDesktop()
    console.log('New files:',installFiles(root,files),' Checked:',files.size)
  } catch(err) {
    console.error(err.message)
    process.exitCode=1
  }
}
