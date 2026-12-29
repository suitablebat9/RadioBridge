import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {join,resolve} from 'node:path';
const repo=resolve(import.meta.dir,'..'),fixtures=JSON.parse(readFileSync(join(repo,'work/fixture-runtime.json'),'utf8'));
for(const kind of ['native','reference']){const f=fixtures[kind],ready=JSON.parse(readFileSync(join(f.root,'ready.json'),'utf8'));assert.equal(ready.pid,f.pid);assert.equal(ready.fixture,true);assert.ok(f.root.startsWith('/private/tmp/radiobridge-fixture-'));process.kill(f.pid,0);}
const native=JSON.parse(readFileSync(join(fixtures.native.root,'state.json'),'utf8')),reference=JSON.parse(readFileSync(join(fixtures.reference.root,'geometry.json'),'utf8'));
assert.deepEqual(native.window,reference.window);assert.deepEqual(native.viewport,reference.layout.viewport);assert.deepEqual(native.hardwareTrace,{});
const result={pass:true,scope:'Live isolated paired fixtures on current macOS; no claim for other OS families',native:{window:native.window,viewport:native.viewport},reference:{window:reference.window,viewport:reference.layout.viewport},zeroRealAdapterEntries:true};writeFileSync(join(repo,'native/evidence/geometry.json'),JSON.stringify(result,null,2));console.log(JSON.stringify(result));
