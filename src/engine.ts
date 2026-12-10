export type Channel = { id: string; name: string; kind: 'axis'|'button'|'hat'; min: number; max: number; value: number };
export type Device = { id: string; name: string; vendor: number; product: number; channels: Channel[] };
export type Calibration = { min: number; center: number; max: number };
export type Target = 'none'|'key'|'mouseX'|'mouseY'|'mouseLeft'|'mouseRight'|'LX'|'LY'|'RX'|'RY'|'LT'|'RT'|'A'|'B'|'X'|'Y'|'LB'|'RB'|'Back'|'Start'|'LS'|'RS'|'Up'|'Down'|'Left'|'Right';
export type Mapping = { id: string; source: string; target: Target; key: string; invert: boolean; deadzone: number; curve: number; threshold: number; direction: 'positive'|'negative'|'both'; calibration?: Calibration };
export type Profile = { version: 1; name: string; mappings: Mapping[]; mouseSpeed: number };
export const keys: Record<string, number> = { A:0,S:1,D:2,F:3,H:4,G:5,Z:6,X:7,C:8,V:9,B:11,Q:12,W:13,E:14,R:15,Y:16,T:17,'1':18,'2':19,'3':20,'4':21,'6':22,'5':23,'9':25,'7':26,'8':28,'0':29,O:31,U:32,I:34,P:35,Return:36,L:37,J:38,K:40,Tab:48,Space:49,Backspace:51,Escape:53,Shift:56,Control:59,Option:58,Left:123,Right:124,Down:125,Up:126 };
export const targets: Target[] = ['none','key','mouseX','mouseY','mouseLeft','mouseRight','LX','LY','RX','RY','LT','RT','A','B','X','Y','LB','RB','Back','Start','LS','RS','Up','Down','Left','Right'];
export const gameButtons = ['A','B','X','Y','LB','RB','Back','Start','LS','RS','Up','Down','Left','Right'];
export const emptyProfile = (): Profile => ({version:1,name:'My RadioMaster',mappings:[],mouseSpeed:700});
export const newMapping = (source: string, target: Target='none'): Mapping => ({id:crypto.randomUUID(),source,target,key:'Space',invert:false,deadzone:0.06,curve:1,threshold:0.5,direction:'positive'});
const clamp = (x:number, lo=-1, hi=1) => Math.min(hi,Math.max(lo,x));
export function normalize(c: Channel, m: Mapping): number {
  if (![c.value,c.min,c.max].every(Number.isFinite) || c.max<=c.min) return 0;
  let n:number;
  if(c.kind==='button') n=c.value>c.min?1:0;
  else if(m.calibration){const a=m.calibration;const d=c.value>=a.center?a.max-a.center:a.center-a.min;n=d>0?(c.value-a.center)/d:0;}
  else n=2*(c.value-c.min)/(c.max-c.min)-1;
  n=clamp(n)*(m.invert?-1:1);
  const a=Math.abs(n),dz=m.deadzone;
  return a<=dz?0:Math.sign(n)*Math.pow((a-dz)/(1-dz),m.curve);
}
export type Output = { keys: string[]; mouseButtons: number[]; mouseX:number; mouseY:number; axes: Record<string,number>; buttons: string[] };
export const neutral = (): Output => ({keys:[],mouseButtons:[],mouseX:0,mouseY:0,axes:{LX:0,LY:0,RX:0,RY:0,LT:-1,RT:-1},buttons:[]});
export function evaluate(profile: Profile, channels: Channel[]): Output {
  const out=neutral(); const byId=new Map(channels.map(c=>[c.id,c]));
  for(const m of profile.mappings){const c=byId.get(m.source);if(!c||m.target==='none')continue;const v=normalize(c,m);
    const active=(m.direction==='negative'?-v:m.direction==='both'?Math.abs(v):v)>=m.threshold;
    if(m.target==='key'&&active)out.keys.push(m.key);
    else if(m.target==='mouseLeft'&&active)out.mouseButtons.push(0);
    else if(m.target==='mouseRight'&&active)out.mouseButtons.push(1);
    else if(m.target==='mouseX')out.mouseX+=v;
    else if(m.target==='mouseY')out.mouseY+=v;
    else if(Object.hasOwn(out.axes,m.target))out.axes[m.target]=(m.target==='LT'||m.target==='RT')&&c.kind==='button'?((c.value>c.min)!==m.invert?1:-1):v;
    else if(gameButtons.includes(m.target)&&active)out.buttons.push(m.target);
  }
  out.keys=[...new Set(out.keys)];out.mouseButtons=[...new Set(out.mouseButtons)];out.buttons=[...new Set(out.buttons)];
  out.mouseX=clamp(out.mouseX);out.mouseY=clamp(out.mouseY);return out;
}
export class OutputLatch {
  heldKeys=new Set<string>();heldButtons=new Set<number>();
  constructor(private key:(key:string,down:boolean)=>void, private mouse:(button:number,down:boolean)=>void){}
  update(out:Output){const k=new Set(out.keys),b=new Set(out.mouseButtons),mod=(x:string)=>['Shift','Control','Option'].includes(x)?1:0;for(const x of [...this.heldKeys].sort((a,b)=>mod(a)-mod(b)))if(!k.has(x))this.key(x,false);for(const x of [...k].sort((a,b)=>mod(b)-mod(a)))if(!this.heldKeys.has(x))this.key(x,true);for(const x of this.heldButtons)if(!b.has(x))this.mouse(x,false);for(const x of b)if(!this.heldButtons.has(x))this.mouse(x,true);this.heldKeys=k;this.heldButtons=b;}
  release(){this.update(neutral());}
}
export function safeOutput(out:Output, state:{armed:boolean;simulation:boolean;connected:boolean;fresh:boolean}):Output{return state.armed&&!state.simulation&&state.connected&&state.fresh?out:neutral();}
export function parseProfile(input:unknown):Profile{
  if(!input||typeof input!=='object')throw Error('Profile must be an object.');const p=input as Profile;
  if(p.version!==1||typeof p.name!=='string'||!p.name.trim()||p.name.length>80||!Array.isArray(p.mappings)||p.mappings.length>128||!Number.isFinite(p.mouseSpeed)||p.mouseSpeed<10||p.mouseSpeed>3000)throw Error('Invalid profile format or mouse speed.');
  const ids=new Set<string>();
  const mappings=p.mappings.map((m):Mapping=>{
    if(!m||typeof m.id!=='string'||ids.has(m.id)||typeof m.source!=='string'||m.source.length>160||!targets.includes(m.target)||!Object.hasOwn(keys,m.key)||typeof m.invert!=='boolean'||!['positive','negative','both'].includes(m.direction)||!Number.isFinite(m.deadzone)||m.deadzone<0||m.deadzone>0.95||!Number.isFinite(m.curve)||m.curve<0.2||m.curve>5||!Number.isFinite(m.threshold)||m.threshold<0.05||m.threshold>1)throw Error('Invalid mapping settings.');
    ids.add(m.id);let calibration:Calibration|undefined;
    if(m.calibration){const c=m.calibration;if(![c.min,c.center,c.max].every(Number.isFinite)||c.min>=c.center||c.center>=c.max)throw Error('Calibration needs min < center < max.');calibration={min:c.min,center:c.center,max:c.max};}
    return {id:m.id,source:m.source,target:m.target,key:m.key,invert:m.invert,deadzone:m.deadzone,curve:m.curve,threshold:m.threshold,direction:m.direction,...(calibration?{calibration}:{})};
  });return {version:1,name:p.name.trim(),mouseSpeed:p.mouseSpeed,mappings};
}
export function gamepadReport(out:Output):Uint8Array{
  const bytes=new Uint8Array(15);const v=new DataView(bytes.buffer);
  for(const [i,key] of ['LX','LY','RX','RY','LT','RT'].entries())v.setInt16(i*2,Math.round(clamp(out.axes[key]??0)*32767),true);
  let mask=0;for(const b of out.buttons){const i=gameButtons.indexOf(b);if(i>=0)mask|=1<<i;}v.setUint16(12,mask,true);bytes[14]=0;return bytes;
}
