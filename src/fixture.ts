// Isolated reference service. This module never imports native.ts or bun:ffi.
import {createInterface} from 'node:readline';
import {emptyProfile,parseProfile,evaluate,type Device} from './engine';
let profile=emptyProfile(),simulation=false,mode='frc';
const device:Device={id:'simulation',name:'Simulation · no system output',vendor:0,product:0,channels:Array.from({length:8},(_,i)=>({id:`sim:${i}`,name:i<4?['Roll','Pitch','Throttle','Yaw'][i]:`Switch ${i-3}`,kind:i<4?'axis':'button',min:i<4?-1024:0,max:i<4?1024:1,value:i<4?Math.round(Math.sin(i)*850):0}))};
if(process.argv.includes('--many-inputs')){for(let i=4;i<8;i++)device.channels.push({id:`extra-axis:${i}`,name:`Axis ${i+1}`,kind:'axis',min:-1024,max:1024,value:i*100});for(let i=4;i<32;i++)device.channels.push({id:`extra-button:${i}`,name:`Switch ${i+1}`,kind:'button',min:0,max:1,value:0});}
const send=(x:unknown)=>console.log(JSON.stringify(x));
createInterface({input:process.stdin}).on('line',line=>{try{const c=JSON.parse(line);if(c.type==='configure'){profile=parseProfile(c.profile);simulation=c.simulation===true;mode=c.mode;}else if(c.type==='arm')throw Error(simulation?'Simulation never emits system inputs.':'Fixture output is disabled.');else if(c.type==='probeVirtual')send({type:'notice',message:'Virtual HID unavailable in isolated fixture.'});else if(c.type==='requestPermission')send({type:'notice',message:'Permission requests are disabled in isolated fixture.'});}catch(e){send({type:'error',message:e instanceof Error?e.message:String(e)});}}).on('close',()=>process.exit(0));
setInterval(()=>send({type:'frame',devices:[],current:simulation?device:undefined,connected:simulation,simulation,armed:false,mode,preview:evaluate(profile,simulation?device.channels:[]),capabilities:{permission:false,virtualAvailable:false,virtualError:'Not probed',managerStatus:0}}),16);
for(const signal of ['SIGTERM','SIGINT'] as const)process.on(signal,()=>process.exit(0));
