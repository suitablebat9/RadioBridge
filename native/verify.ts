import {spawnSync} from 'node:child_process';
import {mkdirSync,writeFileSync,readFileSync} from 'node:fs';
import {resolve,join} from 'node:path';
import {createHash} from 'node:crypto';
const repo=resolve(import.meta.dir,'..'),out=join(repo,'native/evidence');mkdirSync(out,{recursive:true});
const commands=[['bun','test','native/process.test.ts'],['bun','run','typecheck'],['bun','native/fixture-app.ts','--negative-check'],['swift','test','--package-path','native','--jobs','2'],['bun','native/parity.ts'],['bun','native/system-check.ts'],['bun','native/package-check.ts']];
const checks=[];for(const [command,...args] of commands){const start=new Date().toISOString(),r=spawnSync(command,args,{cwd:repo,encoding:'utf8',timeout:180000,maxBuffer:16*1024*1024});const log:string=`check-${checks.length+1}.log`;writeFileSync(join(out,log),(r.stdout??'')+(r.stderr??'')+(r.error?String(r.error):''));checks.push({command:[command,...args],start,exitCode:r.status,signal:r.signal,log});if(r.status!==0){writeFileSync(join(out,'verification.json'),JSON.stringify({complete:false,checks},null,2));throw Error(`Failed ${command} ${args.join(' ')}; see ${log}`)}}
const runtime=JSON.parse(readFileSync(join(repo,'native/artifacts/runtime.json'),'utf8')),executable=join(runtime.nativeApp,'Contents/MacOS/RadioBridge');
writeFileSync(join(out,'verification.json'),JSON.stringify({complete:true,scope:'Deterministic checks only. Screen review, benchmarks, physical hardware and OS compatibility have separate evidence.',checks,build:JSON.parse(readFileSync(join(repo,'native/artifacts/build.json'),'utf8')),binarySHA256:createHash('sha256').update(readFileSync(executable)).digest('hex')},null,2));console.log(JSON.stringify({complete:true,checks:checks.length}));
