import {execFileSync,spawnSync} from 'node:child_process';
import {readFileSync,writeFileSync,mkdtempSync,readdirSync,lstatSync,readlinkSync,existsSync,copyFileSync,renameSync,chmodSync} from 'node:fs';
import {join,resolve} from 'node:path';
import {homedir} from 'node:os';
import {createHash,randomUUID} from 'node:crypto';
const repo=resolve(import.meta.dir,'..'),runtime=JSON.parse(readFileSync(join(repo,'native/artifacts/runtime.json'),'utf8')),reference=JSON.parse(readFileSync(join(repo,'work/package-result.json'),'utf8'));
const root=mkdtempSync('/private/tmp/radiobridge-fixture-apps-'),nonce=randomUUID().replaceAll('-',''),originals=[runtime.nativeApp,reference.app];
const run=(cmd:string,args:string[])=>execFileSync(cmd,args,{encoding:'utf8',stdio:['ignore','pipe','pipe']});
function digest(app:string){const h=createHash('sha256');function walk(rel:string){const p=join(app,rel),s=lstatSync(p);h.update(rel+'\0'+(s.mode&0o777)+'\0');if(s.isSymbolicLink())h.update('link\0'+readlinkSync(p));else if(s.isDirectory())for(const f of readdirSync(p).sort())walk(join(rel,f));else h.update(readFileSync(p));}walk('');return h.digest('hex');}
const before=originals.map(digest);const clones=originals.map((source,i)=>{
 const app=join(root,i===0?'Radio Native Fixture.app':'Radio Electron Fixture.app');
 run('/usr/bin/ditto',['--norsrc',source,app]);
 const info=join(app,'Contents/Info.plist');
 run('/usr/bin/plutil',['-replace','CFBundleIdentifier','-string',`local.radiobridge.fixture.${i===0?'native':'electron'}.r${nonce}`,info]);
 run('/usr/bin/plutil',['-insert','NativeMigrationFixtureOnly','-bool','YES',info]);
 if(i===0){
  // Distinguish the native comparison process from every RadioBridge reference.
  // The normal distributable keeps its original name and executable.
  const executable='RadioNativeReview'+nonce.slice(0,8),label=executable;
  renameSync(join(app,'Contents/MacOS/RadioBridge'),join(app,'Contents/MacOS',executable));
  for(const [key,value] of [['CFBundleExecutable',executable],['CFBundleName',label],['CFBundleDisplayName',label]])run('/usr/bin/plutil',['-replace',key,'-string',value,info]);
 }else{
  const marker=join(app,'Contents/Resources/native-migration-fixture-only');
  writeFileSync(marker,'fixture-only\n');chmodSync(marker,0o444);
  copyFileSync(join(runtime.binaryDirectory,'RadioFixtureLauncher'),join(app,'Contents/MacOS/RadioBridge'));
 }
 chmodSync(info,0o444);
 run('/usr/bin/xattr',['-cr',app]);run('/usr/bin/codesign',['--force','--deep','--sign','-',app]);run('/usr/bin/codesign',['--verify','--strict','--deep',app]);return app;
});
for(let i=0;i<originals.length;i++){if(digest(originals[i])!==before[i])throw Error('Original bundle changed');if(existsSync(join(originals[i],'Contents/Resources/native-migration-fixture-only')))throw Error('Original resource marker present');const q=spawnSync('/usr/bin/plutil',['-extract','NativeMigrationFixtureOnly','raw','-o','-',join(originals[i],'Contents/Info.plist')],{encoding:'utf8'});if(q.status===0)throw Error('Original fixture flag present');}
const record={fixtureOnly:true,root,nativeApp:clones[0],electronApp:clones[1],binaryDirectory:runtime.binaryDirectory,originalsUnchanged:true,originalBundleSHA256:before};writeFileSync(join(repo,'native/artifacts/fixture-runtime.json'),JSON.stringify(record,null,2));
if(process.argv.includes('--negative-check')){const policy=join(root,'negative.sb');writeFileSync(policy,`(version 1)\n(allow default)\n(deny file-read* file-write* (subpath ${JSON.stringify(join(homedir(),'Library'))}))\n(deny iokit-open)\n(deny mach-lookup (global-name-regex ".*(securityd|keychain|Keychain|pasteboard|Pasteboard|pboard|servicemanagement|ServiceManagement|backgroundtaskmanagement|BackgroundTaskManagement).*$"))\n`);const outcomes=clones.map((app,i)=>{const executableName=run('/usr/libexec/PlistBuddy',['-c','Print :CFBundleExecutable',join(app,'Contents/Info.plist')]).trim(),exe=join(app,'Contents/MacOS',executableName);const p=spawnSync('/usr/bin/sandbox-exec',['-f',policy,exe],{encoding:'utf8',timeout:15000});const sentinel=i===0?'RadioNativeFixtureRejected:v1':'RadioElectronFixtureRejected:v1';if(p.status!==78||!p.stderr?.includes(sentinel))throw Error(`Marked ${i} noargs exit=${p.status}, sentinel=${p.stderr?.includes(sentinel)}, signal=${p.signal}: ${p.stderr?.slice(-500)}`);return {kind:i===0?'native':'electron',exitCode:p.status,sentinel:true};});writeFileSync(join(repo,'native/evidence/fixture-only-negative.json'),JSON.stringify({fixtureOnly:true,originalsUnchanged:true,outcomes},null,2));}
console.log(JSON.stringify(record));
