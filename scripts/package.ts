import {packager} from '@electron/packager';
import {cp,mkdir,writeFile,copyFile,mkdtemp,rm,readFile} from 'node:fs/promises';
import {execFileSync} from 'node:child_process';
import path from 'node:path';
import os from 'node:os';
import {Resvg} from '@resvg/resvg-js';
const build=Bun.spawnSync(['bun','run','build'],{stdout:'inherit',stderr:'inherit'});if(build.exitCode)process.exit(build.exitCode);
const version=(await Bun.file('package.json').json()).version;
const stage=path.resolve('work/stage');await mkdir(stage,{recursive:true});await cp('dist',path.join(stage,'dist'),{recursive:true});
const iconset=path.resolve('work/RadioBridge.iconset');await mkdir(iconset,{recursive:true});const svg=await readFile('src/icon.svg','utf8');
for(const size of [16,32,128,256,512])for(const scale of [1,2]){const data=new Resvg(svg,{fitTo:{mode:'width',value:size*scale}}).render().asPng();await writeFile(path.join(iconset,`icon_${size}x${size}${scale===2?'@2x':''}.png`),data);}
const icon=path.resolve('work/RadioBridge.icns');execFileSync('iconutil',['-c','icns',iconset,'-o',icon]);
await writeFile(path.join(stage,'package.json'),JSON.stringify({name:'radiobridge',productName:'RadioBridge',version,description:'RadioMaster USB input mapper for macOS',main:'dist/main.cjs',author:'RadioBridge'}));
let notices='RadioBridge includes Electron, React, React DOM and Bun.\nElectron and Chromium notices are included in the app bundle.\n\n';
for(const name of ['react','react-dom'])notices+=name+'\n'+await readFile(`node_modules/${name}/LICENSE`,'utf8')+'\n\n';
const license=await fetch('https://raw.githubusercontent.com/oven-sh/bun/main/LICENSE.md');if(!license.ok)throw Error('Could not retrieve Bun license.');notices+='Bun\n'+await license.text();
await writeFile(path.join(stage,'THIRD_PARTY_NOTICES.txt'),notices);
const temporary=await mkdtemp(path.join(os.tmpdir(),'radiobridge-package-'));
const apps=await packager({dir:stage,name:'RadioBridge',platform:'darwin',arch:'arm64',icon,electronVersion:'39.8.10',out:temporary,overwrite:true,asar:false,appBundleId:'local.radiobridge.app',appCategoryType:'public.app-category.utilities',extraResource:[process.execPath,path.resolve('dist/native.js')],extendInfo:{NSInputMonitoringUsageDescription:'Read USB joystick channels from your RadioMaster.',NSHumanReadableCopyright:'RadioBridge · Local controller mapping'}});
await mkdir('outputs',{recursive:true});const target=path.join(apps[0],'RadioBridge.app');
// Keep the runtime name fixed even when the invoking Bun binary has a versioned filename.
const copied=path.join(target,'Contents/Resources',path.basename(process.execPath));if(path.basename(copied)!=='bun')await copyFile(copied,path.join(target,'Contents/Resources/bun'));
// File-provider folders add Finder metadata to bundles. Sign on local temporary
// storage and deliver an archive so syncing cannot alter the signature envelope.
try{execFileSync('xattr',['-rd','com.apple.FinderInfo',target],{stdio:'ignore'});}catch{}
execFileSync('codesign',['--force','--deep','--sign','-',target],{stdio:'inherit'});
execFileSync('codesign',['--verify','--deep','--strict',target],{stdio:'inherit'});
const archive=path.resolve('outputs/RadioBridge-macOS-arm64.zip');
execFileSync('ditto',['-c','-k','--keepParent',target,archive]);
await writeFile('work/package-result.json',JSON.stringify({app:target,archive,signature:'ad-hoc, codesign --verify --deep --strict passed',notarized:false},null,2));
await rm('outputs/RadioBridge.app',{recursive:true,force:true});
console.log(`Packaged and ad-hoc signed ${archive}`);
