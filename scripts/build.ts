import {mkdir,writeFile,copyFile} from 'node:fs/promises';
await mkdir('dist',{recursive:true});
for(const [entry,outfile,target,external] of [['src/main.ts','main.cjs','node',['electron']],['src/preload.ts','preload.cjs','node',['electron']],['src/native.ts','native.js','bun',[]],['src/fixture.ts','fixture.js','bun',[]],['src/ui.tsx','ui.js','browser',[]]] as const){
  const result=await Bun.build({entrypoints:[entry],outdir:'dist',naming:outfile,target,format:outfile.endsWith('cjs')?'cjs':'esm',external:[...external],minify:false});if(!result.success){console.error(result.logs);process.exit(1);}
}
await copyFile('src/style.css','dist/style.css');
await copyFile('src/theme.css','dist/theme.css');
await writeFile('dist/index.html','<!doctype html><html lang="en"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src \'self\'; script-src \'self\'; style-src \'self\' \'unsafe-inline\'; img-src \'self\' data:; connect-src \'none\'"><title>RadioBridge</title><link rel="stylesheet" href="./style.css"><link rel="stylesheet" href="./theme.css"></head><body><div id="root"></div><script type="module" src="./ui.js"></script></body></html>');
console.log('Built renderer, desktop shell and native service.');
