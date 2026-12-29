import { app,BrowserWindow,ipcMain,dialog,shell,screen,Menu,globalShortcut } from 'electron';
import { spawn,type ChildProcessWithoutNullStreams } from 'node:child_process';
import { readFile,writeFile,mkdir,rename,lstat,unlink } from 'node:fs/promises';
import {lstatSync,existsSync,writeSync} from 'node:fs';
import path from 'node:path';
import { createInterface } from 'node:readline';
import { emptyProfile,parseProfile,type Profile } from './engine';

if(existsSync(path.join(process.resourcesPath,'native-migration-fixture-only')) && (!process.argv.includes('--fixture')||!process.argv.includes('--use-mock-keychain'))){writeSync(2,'RadioElectronFixtureRejected:v1\n');process.exit(78);}
const smoke=process.argv.includes('--smoke');
const fixture=process.argv.includes('--fixture');
const widthArgument=process.argv.indexOf('--fixture-width');
const fixtureWidth=fixture&&widthArgument>=0?Number(process.argv[widthArgument+1]):1280;
if(fixture&&(!Number.isInteger(fixtureWidth)||fixtureWidth<900||fixtureWidth>1800))throw Error('Fixture width must be within the normal window limits.');
if(fixture)app.commandLine.appendSwitch('use-mock-keychain');
const fixtureRoot=fixture?process.argv[process.argv.indexOf('--root')+1]:'';
if(fixture){if(!fixtureRoot?.startsWith('/private/tmp/radiobridge-fixture-')||path.resolve(fixtureRoot)!==fixtureRoot)throw Error('Isolated fixture root required.');let p=fixtureRoot;while(p!=='/'){try{if(lstatSync(p).isSymbolicLink())throw Error('Fixture links refused.');}catch(e:any){if(e.code!=='ENOENT')throw e;}p=path.dirname(p);}app.setPath('userData',fixtureRoot);}
if(smoke)app.setPath('userData',path.join(process.cwd(),'work/smoke-userdata'));
app.setName('RadioBridge');
let win:BrowserWindow|null=null,child:ChildProcessWithoutNullStreams|null=null,heartbeat:ReturnType<typeof setInterval>|undefined,latest:any=null,profile=emptyProfile(),quitting=false;
const send=(c:unknown)=>{if(child?.stdin.writable)child.stdin.write(JSON.stringify(c)+'\n');};
const emit=(c:unknown)=>{if(win&&!win.isDestroyed())win.webContents.send('state',c);};
const file=()=>path.join(app.getPath('userData'),'profile.json');
// Read-only DOM measurements, evaluated only by the guarded fixture capture.
const fixtureGeometryScript=`(()=>{
  const box=r=>({x:r.x,y:r.y,width:r.width,height:r.height});
  const rect=e=>{
    if(!e)return null;
    const r=e.getBoundingClientRect(),s=getComputedStyle(e);
    const context=document.createElement('canvas').getContext('2d');context.font=s.font;if(s.letterSpacing!=='normal')context.letterSpacing=s.letterSpacing;
    const textAdvances=[...e.childNodes].filter(n=>n.nodeType===Node.TEXT_NODE&&n.textContent.trim()).map(n=>({text:n.textContent.trim(),width:context.measureText(n.textContent.trim()).width}));
    const textRects=[...e.childNodes].filter(n=>n.nodeType===Node.TEXT_NODE&&n.textContent.trim()).flatMap(n=>{
      const range=document.createRange();range.selectNodeContents(n);
      return [...range.getClientRects()].map(box);
    });
    return {...box(r),text:e.innerText||e.value||'',font:s.font,fontFamily:s.fontFamily,fontSize:s.fontSize,fontWeight:s.fontWeight,
      lineHeight:s.lineHeight,letterSpacing:s.letterSpacing,color:s.color,background:s.backgroundColor,
      padding:{top:s.paddingTop,right:s.paddingRight,bottom:s.paddingBottom,left:s.paddingLeft},
      margin:{top:s.marginTop,right:s.marginRight,bottom:s.marginBottom,left:s.marginLeft},
      border:{top:s.borderTopWidth,right:s.borderRightWidth,bottom:s.borderBottomWidth,left:s.borderLeftWidth},
      display:s.display,alignItems:s.alignItems,gap:s.gap,boxSizing:s.boxSizing,flexGrow:s.flexGrow,flexShrink:s.flexShrink,flexBasis:s.flexBasis,textAdvances,textRects,
      optionAdvances:e.options?[...e.options].map(o=>({text:o.text,width:context.measureText(o.text).width})):[]};
  };
  const selectors={
    brand:'.brand',brandIcon:'.brand-icon',brandText:'.brand > span:last-child',brandSubtitle:'.brand small',footer:'.sidebar-bottom',footerIcon:'.local-icon',footerStrong:'.sidebar-bottom strong',footerVersion:'.version',livePanel:'.channels',outputPanel:'.output',
    sectionHeadings:'.section-heading',sectionHeadingGroups:'.section-heading > div',sectionTitles:'.section-heading h2',sectionIndices:'.section-index',
    calibration:'.calibration',calibrationText:'.calibration > div',calibrationTitle:'.calibration strong',calibrationDescription:'.calibration p',calibrationButton:'.calibration button',
    segmented:'.segmented',segmentedButtons:'.segmented button',
    frcPreview:'.frc-preview',frcHeading:'.frc-note',frcHeadingText:'.frc-note strong',frcTable:'.frc-axis-table',frcButtons:'.frc-buttons',frcButtonLabel:'.frc-buttons > .subtle',frcButtonCells:'.frc-buttons span',frcPOV:'.frc-pov',frcPOVCode:'.frc-pov code',frcPOVBold:'.frc-pov b',frcDisclaimer:'.frc-disclaimer',outputFooter:'.output-footer',
    frcHeader:'.frc-axis-table thead',frcHeaderCells:'.frc-axis-table th',frcRows:'.frc-axis-table tbody tr',frcCells:'.frc-axis-table td',
    frcMethods:'.frc-axis-table code',frcDetails:'.frc-axis-table small',frcValues:'.frc-axis-table strong',
    connection:'.connection',connectionMeta:'.device-meta',connectionLabel:'.device-meta .eyebrow',connectionSelect:'.device-meta select',connectionDetail:'.device-detail',
    connectionButton:'.connection > button',signal:'.signal',signalBars:'.signal-bars',signalLabel:'.signal small',nav:'.nav',navIcons:'.nav svg',
    page:'.page',pageTitleRow:'.title-row',pageTitleGroup:'.title-row > div',pageEyebrow:'.title-row .eyebrow',pageTitle:'.title-row h1',
    service:'.service-state',serviceText:'.service-state > span',
    message:'.message',messageButton:'.message button',simulationBanner:'.simulation-banner',
    help:'.help',helpTitle:'.help h2',helpList:'.help ol',helpItems:'.help li',helpPreview:'.help p',helpActions:'.help .button-row',
    gamepad:'.gamepad-preview',sticks:'.sticks',stick:'.stick',stickLabel:'.stick small',triggers:'.trigger-row',triggerTrack:'.trigger-row progress',keycaps:'.keyboard-keys kbd'
  };
  const row=document.querySelector('[data-test="mapping"]');
  const markers=[...document.querySelectorAll('.help li')].map(e=>{
    const s=getComputedStyle(e,'::marker'),c=document.createElement('canvas').getContext('2d');c.font=s.fontStyle+' '+s.fontWeight+' '+s.fontSize+' '+s.fontFamily;
    return {font:s.font,fontFamily:s.fontFamily,fontSize:s.fontSize,fontWeight:s.fontWeight,fontVariantNumeric:s.fontVariantNumeric,
      letterSpacing:s.letterSpacing,content:s.content,listStyleType:s.listStyleType,listStylePosition:s.listStylePosition,
      canvasFont:c.font,advances:Object.fromEntries(['1.','1. ','2. ','4. ',' '].map(text=>[text,c.measureText(text).width]))};
  });
  return {viewport:{width:innerWidth,height:innerHeight},scroll:{x:scrollX,y:scrollY},devicePixelRatio,
    panel:rect(document.querySelector('.mappings')),table:rect(document.querySelector('.mapping-scroll table')),
    cells:row?[...row.children].map(rect):[],controls:row?[...row.querySelectorAll('select,input,button')].map(rect):[],
    markers,measurements:Object.fromEntries(Object.entries(selectors).map(([name,selector])=>[name,{selector,elements:[...document.querySelectorAll(selector)].map(rect)}]))};
})()`;
async function persist(p:Profile){await mkdir(app.getPath('userData'),{recursive:true});await writeFile(file()+'.tmp',JSON.stringify(p,null,2),{mode:0o600});await rename(file()+'.tmp',file());profile=p;}
async function main(){
  const dist=path.join(app.getAppPath(),'dist');
  try{profile=parseProfile(JSON.parse(await readFile(file(),'utf8')));}catch(e:any){if(e.code!=='ENOENT')console.error('Profile load:',e.message);}
  win=new BrowserWindow({width:fixtureWidth,height:870,minWidth:900,minHeight:660,title:'RadioBridge',backgroundColor:'#101216',show:!smoke,webPreferences:{preload:path.join(dist,'preload.cjs'),contextIsolation:true,nodeIntegration:false,sandbox:true}});
  win.webContents.setWindowOpenHandler(()=>({action:'deny'}));win.webContents.on('will-navigate',e=>e.preventDefault());
  const bun=app.isPackaged?path.join(process.resourcesPath,'bun'):process.env.RADIOBRIDGE_BUN||path.join(process.env.HOME||'','.bun/bin/bun');
  const native=fixture?path.join(dist,'fixture.js'):app.isPackaged?path.join(process.resourcesPath,'native.js'):path.join(dist,'native.js');
  child=spawn(bun,[native,...(fixture&&process.argv.includes('--many-inputs')?['--many-inputs']:[])],{stdio:['pipe','pipe','pipe'],env:{PATH:process.env.PATH,HOME:process.env.HOME,TMPDIR:process.env.TMPDIR}});
  let errorLog='';child.stderr.on('data',b=>{errorLog=(errorLog+b.toString()).slice(-2000);console.error(b.toString());});
  child.on('error',e=>emit({type:'error',message:`Native input service: ${e.message}`}));
  child.on('exit',code=>{if(heartbeat)clearInterval(heartbeat);latest=null;if(!quitting)emit({type:'serviceStopped',message:`Native input service stopped (${code}). Output is off. ${errorLog}`});child=null;});
  createInterface({input:child.stdout}).on('line',line=>{try{const event=JSON.parse(line);if(event.type==='frame')latest=event;emit(event);}catch{console.error('Invalid native message.');}});
  heartbeat=setInterval(()=>{const p=fixture?{x:0,y:0}:screen.getCursorScreenPoint();send({type:'heartbeat',x:p.x,y:p.y});},100);
  await win.loadFile(path.join(dist,'index.html'));
  if(!fixture)globalShortcut.register('CommandOrControl+Shift+Escape',()=>{send({type:'stop'});emit({type:'notice',message:'Emergency stop: output released.'});});
  if(fixture){
    await new Promise(r=>setTimeout(r,500));
    const rendererReady=await win.webContents.executeJavaScript("document.querySelector('h1')?.textContent==='RadioMaster input mapper' && document.querySelectorAll('button').length>0");
    if(!rendererReady)throw Error('Fixture reference interface did not render.');
    await writeFile(path.join(fixtureRoot,'ready.json'),JSON.stringify({pid:process.pid,fixture:true,rendererReady:true,physicalHID:false,systemOutput:false}));
    const capture=async(name:string)=>{
      const image=await win!.webContents.capturePage();await writeFile(path.join(fixtureRoot,name),image.toPNG());
      const bounds=win!.getBounds(),content=win!.getContentBounds();
      const layout=await win!.webContents.executeJavaScript(fixtureGeometryScript);
      await writeFile(path.join(fixtureRoot,'geometry.json'),JSON.stringify({window:{width:bounds.width,height:bounds.height},content:{width:content.width,height:content.height},layout},null,2));
    };
    if(process.argv.includes('--capture'))await capture('window.png');
    setInterval(async()=>{try{const req=path.join(fixtureRoot,'capture.request');if((await lstat(req)).isFile()){await unlink(req);await capture('current-view.png');}}catch(e:any){if(e.code!=='ENOENT')console.error(e.message);}},150);
  }
  Menu.setApplicationMenu(Menu.buildFromTemplate([{label:'RadioBridge',submenu:[{role:'about'},{type:'separator'},{label:'Stop all output',accelerator:'CommandOrControl+Shift+Escape',click:()=>send({type:'stop'})},{role:'quit'}]},{label:'Edit',submenu:[{role:'undo'},{role:'redo'},{type:'separator'},{role:'cut'},{role:'copy'},{role:'paste'},{role:'selectAll'}]},{label:'Window',submenu:[{role:'minimize'},{role:'close'}]}]));
  if(smoke){
    await new Promise(r=>setTimeout(r,1800));
    const result=await win.webContents.executeJavaScript(`({title:document.title, heading:document.querySelector('h1')?.textContent, buttons:[...document.querySelectorAll('button')].map(b=>b.textContent), text:document.body.innerText})`);
    if(!result.heading?.includes('RadioMaster input mapper')||!result.buttons.some((s:string)=>s.includes('Simulation'))||!result.text.includes('Local input service ready')||!latest)throw Error('Renderer or native service did not become ready.');
    await win.webContents.executeJavaScript(`document.querySelector('[data-test="simulation"]').click()`);
    await new Promise(r=>setTimeout(r,400));
    const sim=await win.webContents.executeJavaScript(`({channels:document.querySelectorAll('[data-test="channel"]').length, text:document.body.innerText})`);
    if(sim.channels<8||!sim.text.includes('Simulation'))throw Error('Simulation path failed.');
    await win.webContents.executeJavaScript(`document.querySelector('[data-test="preset"]').click()`);
    await new Promise(r=>setTimeout(r,300));
    const rows=await win.webContents.executeJavaScript(`document.querySelectorAll('[data-test="mapping"]').length`);if(rows<4)throw Error('Preset mapping UI failed.');
    await win.webContents.executeJavaScript(`[...document.querySelectorAll('button')].find(b=>b.textContent==='Save changes').click()`);
    await new Promise(r=>setTimeout(r,200));
    const saved=parseProfile(JSON.parse(await readFile(file(),'utf8')));if(saved.mappings.length!==rows)throw Error('Profile save did not persist mappings.');
    const releaseResponse=await win.webContents.executeJavaScript(`window.radio.command({type:'arm'}).then(()=>true).catch(()=>false)`);await new Promise(r=>setTimeout(r,150));if(latest.armed)throw Error('Simulation emitted system output.');
    await mkdir(path.join(process.cwd(),'outputs/verification'),{recursive:true});
    await writeFile(path.join(process.cwd(),'outputs/verification/smoke.json'),JSON.stringify({renderer:result.heading,packaged:app.isPackaged,simulationChannels:sim.channels,presetRows:rows,profilePersisted:saved.mappings.length===rows,simulationArmRefused:!latest.armed,nativeFrames:true,capabilities:latest.capabilities,physicalDevices:latest.devices.map((d:any)=>({name:d.name,channels:d.channels.length})),systemOutputPosted:false},null,2));
    console.log('SMOKE PASS: native service, renderer, simulation and preset mapping.');app.quit();
  }
}
ipcMain.handle('initial',()=>({profile,frame:latest,service:latest?'ready':child?'starting':'stopped'}));
ipcMain.handle('command',(_e,c)=>{if(!c||typeof c!=='object')throw Error('Invalid command.');if(c.type==='configure'){const p=parseProfile(c.profile);send({...c,profile:p});return;}
  if(['arm','stop','probeVirtual','requestPermission'].includes(c.type))send({type:c.type});else throw Error('Unknown command.');});
ipcMain.handle('save',async(_e,p)=>{await persist(parseProfile(p));return profile;});
ipcMain.handle('export',async(_e,p)=>{const valid=parseProfile(p);const result=await dialog.showSaveDialog(win!,{defaultPath:fixture?path.join(fixtureRoot,valid.name+'.json'):valid.name+'.json',filters:[{name:'RadioBridge profile',extensions:['json']}]});if(!result.canceled&&result.filePath)await writeFile(result.filePath,JSON.stringify(valid,null,2));return !result.canceled;});
ipcMain.handle('import',async()=>{const result=await dialog.showOpenDialog(win!,{...(fixture?{defaultPath:fixtureRoot}:{}),properties:['openFile'],filters:[{name:'RadioBridge profile',extensions:['json']}]});if(result.canceled)return null;const body=await readFile(result.filePaths[0],'utf8');if(body.length>256000)throw Error('Profile exceeds 256 KB.');const p=parseProfile(JSON.parse(body));send({type:'stop'});return p;});
ipcMain.handle('settings',(_e,section)=>{const allowed:Record<string,string>={accessibility:'x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility',input:'x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent'};if(allowed[section])return shell.openExternal(allowed[section]);throw Error('Unknown settings section.');});
app.on('before-quit',()=>{quitting=true;globalShortcut.unregisterAll();if(heartbeat)clearInterval(heartbeat);send({type:'stop'});child?.stdin.end();});
app.on('window-all-closed',()=>app.quit());
app.whenReady().then(main).catch(e=>{console.error(e);app.exit(1);});
