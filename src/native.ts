import { dlopen, ptr, toArrayBuffer, type Pointer } from 'bun:ffi';
import { createInterface } from 'node:readline';
import { emptyProfile,evaluate,neutral,OutputLatch,safeOutput,keys,gamepadReport,type Device,type Channel,type Profile,type Output,parseProfile } from './engine';

// All FFI calls below use public CoreFoundation/IOKit/Quartz C entry points.
const lib=(path:string,defs:Record<string,[string[],string]>)=>dlopen(path,Object.fromEntries(Object.entries(defs).map(([name,[args,returns]])=>[name,{args,returns}])) as any).symbols as any;
const cf=lib('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation',{
  CFStringCreateWithCString:[['ptr','ptr','u32'],'ptr'],CFStringGetCString:[['ptr','ptr','i64','u32'],'bool'],
  CFNumberCreate:[['ptr','i32','ptr'],'ptr'],CFNumberGetValue:[['ptr','i32','ptr'],'bool'],
  CFDictionaryCreateMutable:[['ptr','i64','ptr','ptr'],'ptr'],CFDictionarySetValue:[['ptr','ptr','ptr'],'void'],
  CFDataCreate:[['ptr','ptr','i64'],'ptr'],CFRelease:[['ptr'],'void'],CFRetain:[['ptr'],'ptr'],
  CFSetGetCount:[['ptr'],'i64'],CFSetGetValues:[['ptr','ptr'],'void'],CFArrayGetCount:[['ptr'],'i64'],CFArrayGetValueAtIndex:[['ptr','i64'],'ptr'],
  CFRunLoopGetCurrent:[[],'ptr'],CFRunLoopRunInMode:[['ptr','f64','bool'],'i32']
});
const hid=lib('/System/Library/Frameworks/IOKit.framework/IOKit',{
  IOHIDManagerCreate:[['ptr','u32'],'ptr'],IOHIDManagerSetDeviceMatching:[['ptr','ptr'],'void'],IOHIDManagerOpen:[['ptr','u32'],'i32'],
  IOHIDManagerScheduleWithRunLoop:[['ptr','ptr','ptr'],'void'],IOHIDManagerCopyDevices:[['ptr'],'ptr'],IOHIDManagerClose:[['ptr','u32'],'i32'],
  IOHIDDeviceGetProperty:[['ptr','ptr'],'ptr'],IOHIDDeviceOpen:[['ptr','u32'],'i32'],IOHIDDeviceClose:[['ptr','u32'],'i32'],
  IOHIDDeviceCopyMatchingElements:[['ptr','ptr','u32'],'ptr'],IOHIDElementGetType:[['ptr'],'u32'],IOHIDElementGetUsagePage:[['ptr'],'u32'],IOHIDElementGetUsage:[['ptr'],'u32'],IOHIDElementGetCookie:[['ptr'],'u32'],IOHIDElementGetLogicalMin:[['ptr'],'i64'],IOHIDElementGetLogicalMax:[['ptr'],'i64'],
  IOHIDDeviceGetValue:[['ptr','ptr','ptr'],'i32'],IOHIDValueGetIntegerValue:[['ptr'],'i64'],
  IOHIDUserDeviceCreate:[['ptr','ptr'],'ptr'],IOHIDUserDeviceHandleReport:[['ptr','ptr','i64'],'i32']
});
const cg=lib('/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices',{
  AXIsProcessTrusted:[[],'bool'],CGPreflightPostEventAccess:[[],'bool'],CGRequestPostEventAccess:[[],'bool'],
  CGEventCreateKeyboardEvent:[['ptr','u16','bool'],'ptr'],CGEventCreateMouseEvent:[['ptr','u32','f64','f64','u32'],'ptr'],
  CGEventPost:[['u32','ptr'],'void'],CGEventGetType:[['ptr'],'u32'],CGEventSetFlags:[['ptr','u64'],'void']
});
const strings=new Map<string,Pointer>();
function str(x:string){if(!strings.has(x))strings.set(x,cf.CFStringCreateWithCString(null,ptr(Buffer.from(x+'\0')),0x08000100));return strings.get(x)!;}
function text(x:Pointer){if(!x)return '';const b=Buffer.alloc(1024);return cf.CFStringGetCString(x,ptr(b),b.length,0x08000100)?b.toString('utf8').split('\0')[0]:'';}
function number(x:Pointer){if(!x)return 0;const b=new BigInt64Array(1);return cf.CFNumberGetValue(x,4,ptr(b))?Number(b[0]):0;}
function dictionary(values:Record<string,string|number|Uint8Array>){const ref=cf.CFDictionaryCreateMutable(null,0,null,null);const refs:Pointer[]=[];
  for(const [key,value] of Object.entries(values)){let v:Pointer;if(typeof value==='string')v=str(value);else if(typeof value==='number'){const b=new BigInt64Array([BigInt(value)]);v=cf.CFNumberCreate(null,4,ptr(b));refs.push(v);}else{v=cf.CFDataCreate(null,ptr(value),value.length);refs.push(v);}cf.CFDictionarySetValue(ref,str(key),v);}
  return {ref,free(){cf.CFRelease(ref);for(const v of refs)cf.CFRelease(v);}};
}
function pointerList(set:Pointer):Pointer[]{if(!set)return [];const n=Number(cf.CFSetGetCount(set));if(!n)return [];const b=new BigUint64Array(n);cf.CFSetGetValues(set,ptr(b));return [...b].map(x=>Number(x) as Pointer);}
const send=(x:unknown)=>console.log(JSON.stringify(x));
const manager=hid.IOHIDManagerCreate(null,0);if(!manager)throw Error('Could not create HID manager.');
// Restrict enumeration to joysticks/gamepads/multiaxis controls. No keyboard capture.
const match=dictionary({DeviceUsagePage:1});hid.IOHIDManagerSetDeviceMatching(manager,match.ref);match.free();
hid.IOHIDManagerScheduleWithRunLoop(manager,cf.CFRunLoopGetCurrent(),str('kCFRunLoopDefaultMode'));
const managerStatus=hid.IOHIDManagerOpen(manager,0);
type NativeDevice={ref:Pointer;elements:Pointer;channels:{ref:Pointer;info:Channel}[];info:Device};
let devices:NativeDevice[]=[];
const axisNames:Record<number,string>={48:'X',49:'Y',50:'Z',51:'Rx',52:'Ry',53:'Rz',54:'Slider',55:'Dial',56:'Wheel',57:'Hat'};
function releaseDevices(){for(const d of devices){hid.IOHIDDeviceClose(d.ref,0);cf.CFRelease(d.elements);cf.CFRelease(d.ref);}devices=[];}
function scan(){releaseDevices();const set=hid.IOHIDManagerCopyDevices(manager);
  for(const ref of pointerList(set)){const prop=(k:string)=>hid.IOHIDDeviceGetProperty(ref,str(k));const usage=number(prop('PrimaryUsage'));const page=number(prop('PrimaryUsagePage'));const name=text(prop('Product'))||'USB Joystick';
    if(page!==1||![4,5,8].includes(usage)||name.startsWith('RadioBridge Virtual'))continue;
    const opened=hid.IOHIDDeviceOpen(ref,0);if(opened!==0)continue;
    const elements=hid.IOHIDDeviceCopyMatchingElements(ref,null,0);if(!elements){hid.IOHIDDeviceClose(ref,0);continue;}
    const channels:NativeDevice['channels']=[];
    for(let i=0;i<Number(cf.CFArrayGetCount(elements));i++){const e=cf.CFArrayGetValueAtIndex(elements,i),type=hid.IOHIDElementGetType(e),p=hid.IOHIDElementGetUsagePage(e),u=hid.IOHIDElementGetUsage(e),cookie=hid.IOHIDElementGetCookie(e);if(type<1||type>4||!(p===9||p===2||p===1&&u>=48&&u<=57))continue;
      const min=Number(hid.IOHIDElementGetLogicalMin(e)),max=Number(hid.IOHIDElementGetLogicalMax(e));if(max<=min)continue;
      channels.push({ref:e,info:{id:`${p}:${u}:${cookie}`,name:p===9?`Button ${u}`:p===1?(axisNames[u]||`Axis ${u}`):`Control ${u}`,kind:p===9?'button':p===1&&u===57?'hat':'axis',min,max,value:p===9?min:(min+max)/2}});
    }
    const vendor=number(prop('VendorID')),product=number(prop('ProductID')),serial=text(prop('SerialNumber'));
    cf.CFRetain(ref);devices.push({ref,elements,channels,info:{id:`${vendor}:${product}:${serial||number(prop('LocationID'))}`,name,vendor,product,channels:channels.map(c=>c.info)}});
  }if(set)cf.CFRelease(set);
}
function read(d:NativeDevice){let ok=0;const slot=new BigUint64Array(1);for(const c of d.channels){slot[0]=0n;const result=hid.IOHIDDeviceGetValue(d.ref,c.ref,ptr(slot));if(result===0&&slot[0]){c.info.value=Number(hid.IOHIDValueGetIntegerValue(Number(slot[0])));ok++;}}return ok>0;}

// Generic HID gamepad with Xbox-style logical controls, not an Xbox identity spoof.
export const descriptor=new Uint8Array([0x05,0x01,0x09,0x05,0xa1,0x01,0x15,0x01,0x26,0xff,0x7f,0x16,0x01,0x80,0x75,0x10,0x95,0x06,0x09,0x30,0x09,0x31,0x09,0x33,0x09,0x34,0x09,0x32,0x09,0x35,0x81,0x02,0x05,0x09,0x19,0x01,0x29,0x10,0x15,0x00,0x25,0x01,0x75,0x01,0x95,0x10,0x81,0x02,0x75,0x08,0x95,0x01,0x81,0x03,0xc0]);
let virtual:Pointer|null=null;let virtualError='Not probed';let virtualAvailable=false;
function probeVirtual(){if(virtual)return true;const d=dictionary({ReportDescriptor:descriptor,Product:'RadioBridge Virtual Gamepad',Manufacturer:'RadioBridge',VendorID:0x1209,ProductID:0x5242,PrimaryUsagePage:1,PrimaryUsage:5,Transport:'Virtual'});
  virtual=hid.IOHIDUserDeviceCreate(null,d.ref);d.free();virtualAvailable=!!virtual;virtualError=virtual?'Generic virtual HID created. Game recognition depends on the game.':'macOS refused virtual HID creation. A signed entitlement/driver may be required; keyboard/mouse mapping remains available.';
  if(virtual){const r=gamepadReport(neutral());const code=hid.IOHIDUserDeviceHandleReport(virtual,ptr(r),r.length);if(code!==0){virtualError=`Virtual report rejected (${code}).`;cf.CFRelease(virtual);virtual=null;virtualAvailable=false;}}
  return virtualAvailable;
}
function virtualReport(out:Output){if(!virtual)return;const bytes=gamepadReport(out);const code=hid.IOHIDUserDeviceHandleReport(virtual,ptr(bytes),bytes.length);if(code!==0){virtualError=`Virtual report rejected (${code}).`;armed=false;}}
let cursor={x:0,y:0},flags=0;const modifiers:Record<string,number>={Shift:1<<17,Control:1<<18,Option:1<<19};
const keyEvent=(key:string,down:boolean)=>{const code=keys[key];if(code===undefined)return;if(modifiers[key])flags=down?flags|modifiers[key]:flags&~modifiers[key];const e=cg.CGEventCreateKeyboardEvent(null,code,down);if(e){cg.CGEventSetFlags(e,flags);cg.CGEventPost(0,e);cf.CFRelease(e);}};
function mouseEvent(button:number,down:boolean){const e=cg.CGEventCreateMouseEvent(null,button===0?(down?1:2):(down?3:4),cursor.x,cursor.y,button);if(e){cg.CGEventPost(0,e);cf.CFRelease(e);}}
const latch=new OutputLatch(keyEvent,mouseEvent);
let profile:Profile=emptyProfile(),selected='',simulation=false,armed=false,mode:'keyboard'|'gamepad'='keyboard',lastHeartbeat=0,lastTick=performance.now(),lastScan=0,lastCapability=0,permission=false;
function stop(){armed=false;latch.release();flags=0;virtualReport(neutral());if(virtual){cf.CFRelease(virtual);virtual=null;} }
function simDevice(t:number):Device{return {id:'simulation',name:'Simulation · no system output',vendor:0,product:0,channels:Array.from({length:8},(_,i)=>({id:`sim:${i}`,name:i<4?['Roll','Pitch','Throttle','Yaw'][i]:`Switch ${i-3}`,kind:i<4?'axis':'button',min:i<4?-1024:0,max:i<4?1024:1,value:i<4?Math.round(Math.sin(t/1100+i)*850):Math.floor(t/(1500+i*100))%2}))};}
function capabilities(){permission=!!cg.AXIsProcessTrusted()&&!!cg.CGPreflightPostEventAccess();return {permission,virtualAvailable,virtualError,managerStatus};}
scan();
if(process.argv.includes('--probe')){
  const v=probeVirtual();const e=cg.CGEventCreateKeyboardEvent(null,49,false);const mouse=cg.CGEventCreateMouseEvent(null,5,0,0,0);const nativeEvents={keyboardConstructed:!!e,mouseConstructed:!!mouse,mouseType:mouse?cg.CGEventGetType(mouse):null,posted:false};if(e)cf.CFRelease(e);if(mouse)cf.CFRelease(mouse);
  cf.CFRunLoopRunInMode(str('kCFRunLoopDefaultMode'),0.02,true);
  send({type:'probe',platform:process.platform,arch:process.arch,devices:devices.map(d=>({...d.info,readable:read(d)})),capabilities:capabilities(),virtualCreate:v,nativeEvents});stop();releaseDevices();hid.IOHIDManagerClose(manager,0);cf.CFRelease(manager);process.exit(0);
}
createInterface({input:process.stdin}).on('line',line=>{try{const c=JSON.parse(line);switch(c.type){
  case 'heartbeat':lastHeartbeat=performance.now();if(Number.isFinite(c.x)&&Number.isFinite(c.y))cursor={x:c.x,y:c.y};break;
  case 'configure':stop();profile=parseProfile(c.profile);selected=typeof c.selected==='string'?c.selected:'';simulation=c.simulation===true;mode=c.mode==='gamepad'?'gamepad':'keyboard';break;
  case 'arm':if(simulation)throw Error('Simulation never emits system inputs.');if(!devices.some(d=>d.info.id===selected))throw Error('Select a connected physical joystick.');if(mode==='keyboard'&&!capabilities().permission)throw Error('Enable Accessibility for RadioBridge before starting output.');if(mode==='gamepad'&&!probeVirtual())throw Error(virtualError);lastHeartbeat=performance.now();armed=true;break;
  case 'stop':stop();break;
  case 'probeVirtual':if(!armed){probeVirtual();if(virtual){cf.CFRelease(virtual);virtual=null;}}break;
  case 'requestPermission':cg.CGRequestPostEventAccess();break;
}}catch(e){send({type:'error',message:String(e instanceof Error?e.message:e)});}}).on('close',()=>{stop();process.exit(0);});
const timer=setInterval(()=>{try{const now=performance.now();const dt=Math.min(0.04,(now-lastTick)/1000);lastTick=now;cf.CFRunLoopRunInMode(str('kCFRunLoopDefaultMode'),0,true);
  if(now-lastScan>2000){scan();lastScan=now;}
  if(now-lastCapability>1000){capabilities();lastCapability=now;}
  const d=devices.find(d=>d.info.id===selected);const connected=simulation||!!d&&read(d!);const current=simulation?simDevice(now):d?.info;const channels=current?.channels||[];const preview=evaluate(profile,channels);
  if(armed&&(!connected||now-lastHeartbeat>750||mode==='keyboard'&&!permission))stop();
  const out=safeOutput(preview,{armed,simulation,connected,fresh:now-lastHeartbeat<=750});
  if(mode==='keyboard'){latch.update(out);if(armed&&(out.mouseX||out.mouseY)){const x=cursor.x+out.mouseX*profile.mouseSpeed*dt,y=cursor.y+out.mouseY*profile.mouseSpeed*dt;const e=cg.CGEventCreateMouseEvent(null,latch.heldButtons.has(0)?6:latch.heldButtons.has(1)?7:5,x,y,latch.heldButtons.has(0)?0:latch.heldButtons.has(1)?1:0);if(e){cg.CGEventPost(0,e);cursor={x,y};cf.CFRelease(e);}}}else virtualReport(out);
  send({type:'frame',devices:devices.map(d=>({...d.info,channels:d.info.channels.map(c=>({...c}))})),current,connected,simulation,armed,mode,preview,capabilities:{permission,virtualAvailable,virtualError,managerStatus}});
}catch(e){stop();send({type:'error',message:String(e)});}},16);
for(const signal of ['SIGTERM','SIGINT'] as const)process.on(signal,()=>{clearInterval(timer);stop();releaseDevices();hid.IOHIDManagerClose(manager,0);cf.CFRelease(manager);process.exit(0);});
