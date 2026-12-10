// Run in the repository root with Node 22 (e.g. GitHub Codespaces).
// Downloads licensed stock references; never touches database or credentials.
import {mkdir,readFile,writeFile,rename} from 'node:fs/promises';
const dir=new URL('../public/media/',import.meta.url);
await mkdir(dir,{recursive:true});
const ids=[6941115,34930117,17056221,6135696,34930140,17471377,34930151,36207029,34941684,5238012,6135684,35491156];
const valid=b=>b.length>2000&&b[0]===255&&b[1]===216&&b[2]===255;
let errors=0;
for(const id of ids){
 const dest=new URL(`vera-${id}.jpg`,dir);
 try{const old=await readFile(dest);if(valid(old)){console.log(`OK ${id} (já salvo)`);continue;}}catch{}
 try{
  const width=id===34941684?1200:ids.indexOf(id)>=8?1000:640;
  const url=`https://images.pexels.com/photos/${id}/pexels-photo-${id}.jpeg?auto=compress&cs=tinysrgb&w=${width}`;
  const r=await fetch(url,{signal:AbortSignal.timeout(18000)});
  if(!r.ok)throw new Error(`HTTP ${r.status}`);
  const data=new Uint8Array(await r.arrayBuffer());
  if(!valid(data))throw new Error('A resposta não é um JPEG válido');
  const temp=new URL(`vera-${id}.tmp`,dir);await writeFile(temp,data);await rename(temp,dest);console.log(`OK ${id} (${Math.round(data.length/1024)} KB)`);
 }catch(e){errors++;console.error(`FALHA ${id}: ${e.message}`);}
}
console.log(`${ids.length-errors}/${ids.length} fotografias disponíveis localmente.`);
if(errors)process.exitCode=1;
