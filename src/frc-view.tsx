import React from 'react';
import {frcSnapshot} from './frc';
import type {Output,Profile,Channel} from './engine';
export function FrcView({output,profile,channels}:{output?:Output;profile:Profile;channels:Channel[]}){
  const state=frcSnapshot(output);
  function source(target:string){const m=profile.mappings.find(m=>m.target===target),c=channels.find(c=>c.id===m?.source);return c?`${c.name} · raw ${c.value}`:m?'Source disconnected':'Unmapped';}
  return <div className="frc-preview" data-test="frc-preview"><div className="frc-note"><strong>WPILib XboxController</strong></div>
    <table className="frc-axis-table"><thead><tr><th>AXIS</th><th>ROBOT CODE READS</th><th>VALUE</th></tr></thead><tbody>{state.axes.map(a=><tr key={a.index}><td>{a.index}</td><td><code>{a.method}</code><small>{source(a.target)}</small></td><td><strong data-test="frc-axis" data-axis={a.index}>{a.value.toFixed(3)}</strong><small>{a.min} to {a.max}</small></td></tr>)}</tbody></table>
    <div className="frc-buttons"><div className="subtle">BUTTONS · 1–10</div><div>{state.buttons.map(b=><span key={b.index} title={`${b.method} · ${source(b.target)}`} className={b.pressed?'is-pressed':''}><b>{b.index}</b>{b.target}<small>{b.pressed?'true':'false'}</small></span>)}</div></div>
    <div className="frc-pov"><code>getPOV()</code><strong data-test="frc-pov">{state.pov===-1?'-1 · released':`${state.pov}°`}</strong></div>
    <p className="frc-disclaimer">Driver Station compatibility is unverified.</p>
  </div>;
}
