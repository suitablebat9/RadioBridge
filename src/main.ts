import { app,BrowserWindow,ipcMain,dialog,shell,screen,Menu,globalShortcut } from 'electron';
import { spawn,type ChildProcessWithoutNullStreams } from 'node:child_process';
import { readFile,writeFile,mkdir,rename } from 'node:fs/promises';
import path from 'node:path';
import { createInterface } from 'node:readline';
import { emptyProfile,parseProfile,type Profile } from './engine';

const smoke=process.argv.includes('--smoke');
if(smoke)app.setPath('userData',path.join(process.cwd(),'work/smoke-userdata'));
app.setName('RadioBridge');
let win:BrowserWindow|null=null,child:ChildProcessWithoutNullStreams|null=null,heartbeat:ReturnType<typeof setInterval>|undefined,latest:any=null,profile=emptyProfile(),quitting=false;
const send=(c:unknown)=>{if(child?.stdin.writable)child.stdin.write(JSON.stringify(c)+'\n');};
const emit=(c:unknown)=>{if(win&&!win.isDestroyed())win.webContents.send('state',c);};
const file=()=>path.join(app.getPath('userData'),'profile.json');
async function persist(p:Profile){await mkdir(app.getPath('userData'),{recursive:true});await writeFile(file()+'.tmp',JSON.stringify(p,null,2),{mode:0o600});await rename(file()+'.tmp',file());profile=p;}
async function main(){
  const dist=path.join(app.getAppPath(),'dist');
  try{profile=parseProfile(JSON.parse(await readFile(file(),'utf8')));}catch(e:any){if(e.code!=='ENOENT')console.error('Profile load:',e.message);}
  win=new BrowserWindow({width:1280,height:870,minWidth:900,minHeight:660,title:'RadioBridge',backgroundColor:'#101216',show:!smoke,webPreferences:{preload:path.join(dist,'preload.cjs'),contextIsolation:true,nodeIntegration:false,sandbox:true}});
  win.webContents.setWindowOpenHandler(()=>({action:'deny'}));win.webContents.on('will-navigate',e=>e.preventDefault());
  const bun=app.isPackaged?path.join(process.resourcesPath,'bun'):process.env.RADIOBRIDGE_BUN||path.join(process.env.HOME||'','.bun/bin/bun');
  const native=app.isPackaged?path.join(process.resourcesPath,'native.js'):path.join(dist,'native.js');
  child=spawn(bun,[native],{stdio:['pipe','pipe','pipe'],env:{PATH:process.env.PATH,HOME:process.env.HOME,TMPDIR:process.env.TMPDIR}});
  let errorLog='';child.stderr.on('data',b=>{errorLog=(errorLog+b.toString()).slice(-2000);console.error(b.toString());});
  child.on('error',e=>emit({type:'error',message:`Native input service: ${e.message}`}));
  child.on('exit',code=>{if(heartbeat)clearInterval(heartbeat);latest=null;if(!quitting)emit({type:'serviceStopped',message:`Native input service stopped (${code}). Output is off. ${errorLog}`});child=null;});
  createInterface({input:child.stdout}).on('line',line=>{try{const event=JSON.parse(line);if(event.type==='frame')latest=event;emit(event);}catch{console.error('Invalid native message.');}});
  heartbeat=setInterval(()=>{const p=screen.getCursorScreenPoint();send({type:'heartbeat',x:p.x,y:p.y});},100);
  await win.loadFile(path.join(dist,'index.html'));
  globalShortcut.register('CommandOrControl+Shift+Escape',()=>{send({type:'stop'});emit({type:'notice',message:'Emergency stop: output released.'});});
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
ipcMain.handle('export',async(_e,p)=>{const valid=parseProfile(p);const result=await dialog.showSaveDialog(win!,{defaultPath:valid.name+'.json',filters:[{name:'RadioBridge profile',extensions:['json']}]});if(!result.canceled&&result.filePath)await writeFile(result.filePath,JSON.stringify(valid,null,2));return !result.canceled;});
ipcMain.handle('import',async()=>{const result=await dialog.showOpenDialog(win!,{properties:['openFile'],filters:[{name:'RadioBridge profile',extensions:['json']}]});if(result.canceled)return null;const body=await readFile(result.filePaths[0],'utf8');if(body.length>256000)throw Error('Profile exceeds 256 KB.');const p=parseProfile(JSON.parse(body));send({type:'stop'});return p;});
ipcMain.handle('settings',(_e,section)=>{const allowed:Record<string,string>={accessibility:'x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility',input:'x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent'};if(allowed[section])return shell.openExternal(allowed[section]);throw Error('Unknown settings section.');});
app.on('before-quit',()=>{quitting=true;globalShortcut.unregisterAll();if(heartbeat)clearInterval(heartbeat);send({type:'stop'});child?.stdin.end();});
app.on('window-all-closed',()=>app.quit());
app.whenReady().then(main).catch(e=>{console.error(e);app.exit(1);});
