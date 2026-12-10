export {};
const build=Bun.spawnSync(['bun','run','build'],{stdout:'inherit',stderr:'inherit'});if(build.exitCode)process.exit(build.exitCode);
const p=Bun.spawn(['./node_modules/.bin/electron','.','--smoke'],{stdout:'inherit',stderr:'inherit'});const deadline=setTimeout(()=>{p.kill();console.error('Smoke test timeout');process.exit(1);},25000);const code=await p.exited;clearTimeout(deadline);process.exit(code);
