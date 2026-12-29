import {readFileSync,mkdtempSync,writeFileSync,openSync,closeSync} from 'node:fs';
import {spawn,execFileSync} from 'node:child_process';
import {join,resolve} from 'node:path';
import {setTimeout as delay} from 'node:timers/promises';
import {stopChild} from './process';
const repo=resolve(import.meta.dir,'..'),runtime=JSON.parse(readFileSync(join(repo,'native/artifacts/fixture-runtime.json'),'utf8'));
if(runtime.fixtureOnly!==true)throw Error('Marked GUI runtime required');for(const app of [runtime.nativeApp,runtime.electronApp]){const marker=execFileSync('/usr/bin/plutil',['-extract','NativeMigrationFixtureOnly','raw','-o','-',join(app,'Contents/Info.plist')],{encoding:'utf8'}).trim();if(marker!=='true')throw Error('Unmarked GUI bundle refused');}
let result:Record<string,unknown>={fixtureOnly:true,fixtureBuildRoot:runtime.root};try{const prior=JSON.parse(readFileSync(join(repo,'work/fixture-runtime.json'),'utf8'));if(prior.fixtureOnly===true&&prior.fixtureBuildRoot===runtime.root)result=prior;}catch{}
const entries=process.argv.includes('--native-only')?[['native',runtime.nativeApp]]:process.argv.includes('--reference-only')?[['reference',runtime.electronApp]]:[['native',runtime.nativeApp],['reference',runtime.electronApp]];
const widthIndex=process.argv.indexOf('--width'),viewportArgs=widthIndex<0?[]:['--fixture-width',process.argv[widthIndex+1]];
if(widthIndex>=0&&(!/^\d+$/.test(viewportArgs[1]??'')||Number(viewportArgs[1])<900||Number(viewportArgs[1])>1800))throw Error('Fixture width must be 900–1800.');
const owned:ReturnType<typeof spawn>[]=[];
try {
for(const [kind,app] of entries){const root=mkdtempSync(`/private/tmp/radiobridge-fixture-${kind}-`),extra=[...(process.argv.includes('--many-inputs')?['--many-inputs']:[]),...(kind==='reference'?['--use-mock-keychain']:[])];const executable=execFileSync('/usr/bin/plutil',['-extract','CFBundleExecutable','raw','-o','-',join(app,'Contents/Info.plist')],{encoding:'utf8'}).trim();if(kind==='native'?!/^RadioNativeReview[a-f0-9]{8}$/.test(executable):executable!=='RadioBridge')throw Error('Fixture executable identity refused');const logs=[openSync(join(root,'stdout.log'),'w'),openSync(join(root,'stderr.log'),'w')];const child=spawn(join(app,'Contents/MacOS',executable),['--fixture','--root',root,'--capture',...viewportArgs,...extra],{cwd:repo,detached:true,stdio:['ignore',logs[0],logs[1]]});logs.forEach(fd=>closeSync(fd));owned.push(child);let spawnError:Error|undefined;child.on('error',error=>{spawnError=error});child.unref();let ready=false;for(let i=0;i<100;i++){if(spawnError)throw spawnError;if(child.exitCode!==null||child.signalCode!==null)break;try{const record=JSON.parse(readFileSync(join(root,'ready.json'),'utf8'));if(record.pid!==child.pid||!record.fixture)throw Error('Wrong fixture readiness');process.kill(child.pid!,0);ready=true;break;}catch{}await delay(100);}if(!ready){if(child.exitCode===null&&child.signalCode===null)child.kill();throw Error(kind+' fixture failed to become ready');}result[kind]={app,root,pid:child.pid};}
} catch(error) {
    await Promise.all(owned.filter(child=>child.pid!==undefined).map(child=>stopChild(child)));
    writeFileSync(join(repo,'native/evidence/paired-launch-failure.json'),JSON.stringify({failed:true,children:owned.map(child=>({pid:child.pid,exitCode:child.exitCode,signal:child.signalCode})),cleaned:true},null,2));
    throw error;
}
writeFileSync(join(repo,'work/fixture-runtime.json'),JSON.stringify(result,null,2));console.log(result);
