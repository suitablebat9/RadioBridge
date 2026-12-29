import type {ChildProcess} from 'node:child_process';

export function waitForExit(child: ChildProcess): Promise<void> {
  if (child.exitCode !== null || child.signalCode !== null) return Promise.resolve();
  return new Promise((resolve, reject) => {
    child.once('exit', () => resolve());
    child.once('error', reject);
  });
}

export async function stopChild(child: ChildProcess, options: {graceMs?: number} = {}): Promise<void> {
  const graceMs = options.graceMs ?? 5000;
  if (!Number.isFinite(graceMs) || graceMs <= 0) throw new Error('Invalid graceful termination interval');
  const exited = () => child.exitCode !== null || child.signalCode !== null;
  if (exited()) return;
  for (let attempt = 0; attempt < 2; attempt++) {
    const stopped = await new Promise<boolean>((resolve, reject) => {
      const cleanup = () => {
        clearTimeout(timer);
        child.removeListener('exit', onExit);
        child.removeListener('error', onError);
      };
      const onExit = () => { cleanup(); resolve(true); };
      const onError = (error: Error) => { cleanup(); reject(new Error(`Fixture PID ${child.pid ?? 'unknown'} termination failed: ${error.message}`)); };
      const timer = setTimeout(() => { cleanup(); resolve(exited()); }, graceMs);
      child.once('exit', onExit);
      child.once('error', onError);
      if (exited()) onExit();
      else {
        try { child.kill('SIGTERM'); } catch (error) { onError(error as Error); }
      }
    });
    if (stopped) return;
  }
  throw new Error(`Fixture PID ${child.pid ?? 'unknown'} refused graceful termination after 2 SIGTERM attempts (${graceMs * 2}ms); process left running`);
}
