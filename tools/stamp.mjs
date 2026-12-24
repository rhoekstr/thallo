/* Lists every file in web/ inside web/sw.js, with a version made from their contents. Run: node tools/stamp.mjs */
import fs from 'node:fs';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';

const WEB=fileURLToPath(new URL('../web/',import.meta.url)),SW=path.join(WEB,'sw.js');
const SKIP=/(^|\/)\.|^sw\.js$|^share\.png$|LICENSE/;

export function stamped(){
 const files=fs.readdirSync(WEB,{recursive:true}).map(f=>f.split(path.sep).join('/')).filter(f=>!SKIP.test(f)&&fs.statSync(path.join(WEB,f)).isFile()).sort();
 const sw=fs.readFileSync(SW,'utf8'),hash=createHash('sha256').update(sw.replace(/^const (VERSION|FILES)=.*$/gm,''));
 for(const f of files)hash.update(f).update(fs.readFileSync(path.join(WEB,f)));
 /* the page itself is kept under ./, the address people open */
 const list=['./',...files.filter(f=>f!=='index.html')];
 return sw.replace(/^const VERSION=.*$/m,`const VERSION='${hash.digest('hex').slice(0,10)}';`).replace(/^const FILES=.*$/m,`const FILES=${JSON.stringify(list)};`)}

if(process.argv[1]===fileURLToPath(import.meta.url)){fs.writeFileSync(SW,stamped());console.log(stamped().match(/^const (VERSION|FILES)=.*$/gm).join('\n'))}
