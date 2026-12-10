import {neutral,newMapping,type Output,type Channel,type Mapping} from './engine';
export const frcAxes=[
  {index:0,target:'LX',method:'getLeftX()',label:'Left stick X',min:-1,max:1},
  {index:1,target:'LY',method:'getLeftY()',label:'Left stick Y',min:-1,max:1},
  {index:2,target:'LT',method:'getLeftTriggerAxis()',label:'Left trigger',min:0,max:1},
  {index:3,target:'RT',method:'getRightTriggerAxis()',label:'Right trigger',min:0,max:1},
  {index:4,target:'RX',method:'getRightX()',label:'Right stick X',min:-1,max:1},
  {index:5,target:'RY',method:'getRightY()',label:'Right stick Y',min:-1,max:1},
] as const;
export const frcButtons=['A','B','X','Y','LB','RB','Back','Start','LS','RS'] as const;
const buttonMethods=['getAButton()','getBButton()','getXButton()','getYButton()','getLeftBumperButton()','getRightBumperButton()','getBackButton()','getStartButton()','getLeftStickButton()','getRightStickButton()'];
export function frcSnapshot(out:Output=neutral()){
  const clamp=(n:number)=>Number.isFinite(n)?Math.max(-1,Math.min(1,n)):0;
  const axes=frcAxes.map(a=>({...a,value:a.target==='LT'||a.target==='RT'?(clamp(out.axes[a.target]??-1)+1)/2:clamp(out.axes[a.target]??0)}));
  const buttons=frcButtons.map((target,i)=>({index:i+1,target,method:buttonMethods[i],pressed:out.buttons.includes(target)}));
  const x=Number(out.buttons.includes('Right'))-Number(out.buttons.includes('Left')),y=Number(out.buttons.includes('Down'))-Number(out.buttons.includes('Up'));
  const pov=x===0&&y===0?-1:(Math.round(Math.atan2(x,-y)*180/Math.PI)+360)%360;
  return {axes,buttons,pov};
}
export function frcPreset(channels:Channel[]):Mapping[]{
  const axes=channels.filter(c=>c.kind==='axis'),buttons=channels.filter(c=>c.kind==='button');
  const targets=['LX','LY','RX','RY','LT','RT'] as const;
  return [...axes.slice(0,6).map((c,i)=>newMapping(c.id,targets[i])),...buttons.slice(0,10).map((c,i)=>newMapping(c.id,frcButtons[i]))];
}
