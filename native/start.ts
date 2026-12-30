import {readFileSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
const runtime=JSON.parse(readFileSync(new URL('./artifacts/runtime.json',import.meta.url),'utf8'));
execFileSync('/usr/bin/open',[runtime.nativeApp],{stdio:'inherit'});
