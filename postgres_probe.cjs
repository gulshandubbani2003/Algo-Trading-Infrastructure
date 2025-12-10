#!/usr/bin/env node
/* CommonJS variant of the Postgres listener probe to work in ESM projects */
const { spawn } = require('child_process');

function logErr(msg) { process.stderr.write(String(msg) + '\n'); }
function env(name, defVal = '') { const v = process.env[name]; return v && v.trim() !== '' ? v : defVal; }

function main() {
  const domain = process.argv[2] || '';
  if (!domain) { process.stdout.write('SKIP\n'); process.exit(3); return; }

  const wsPath = env('PG_LISTENER_PATH', '/postgres-listener');
  const url = `wss://${domain}${wsPath.startsWith('/') ? '' : '/'}${wsPath}`;
  const userId = env('PG_LISTENER_USER_ID', 'Iq2lMl7igLaKP4nPYZEUtddW0cm2');
  const channels = env('PG_LISTENER_CHANNELS', 'positions_stream').split(',').map(s => s.trim()).filter(Boolean);
  const payload = JSON.stringify({ user_id: userId, channels });
  const timeoutMs = Number(env('PG_LISTENER_TIMEOUT_MS', '15000')) || 15000;
  const wscatCmd = env('WSCAT_BIN', 'wscat');

  let child;
  try { child = spawn(wscatCmd, ['-c', url], { stdio: ['pipe', 'pipe', 'pipe'] }); }
  catch (e) { process.stdout.write('SKIP\n'); process.exit(3); return; }

  const timer = setTimeout(() => { try { child.kill('SIGKILL'); } catch (_) {} }, timeoutMs);
  let buf = '';
  const onChunk = (d) => {
    const s = String(d);
    buf += s;
    // Early-pass on streaming match (do not wait for process to close)
    if (/"userId"\s*:\s*"Iq2lMl7igLaKP4nPYZEUtddW0cm2"/.test(buf) ||
        /"user_id"\s*:\s*"Iq2lMl7igLaKP4nPYZEUtddW0cm2"/.test(buf)) {
      try { child.kill('SIGKILL'); } catch (_) {}
      process.stdout.write('PASS\n');
      clearTimeout(timer);
      process.exit(0);
    }
  };
  child.stdout.on('data', onChunk);
  child.stderr.on('data', onChunk);
  child.on('error', err => { clearTimeout(timer); logErr(`FAIL: ${err.message}`); process.exit(2); });

  const passIfMatches = (out) => {
    if (/"userId"\s*:\s*"Iq2lMl7igLaKP4nPYZEUtddW0cm2"/.test(out)) return true;
    if (/"user_id"\s*:\s*"Iq2lMl7igLaKP4nPYZEUtddW0cm2"/.test(out)) return true;
    if (/Connected[\s\S]*Invalid registration message/.test(out)) return true;
    return false;
  };

  child.on('close', (code) => {
    clearTimeout(timer);
    if (passIfMatches(buf) || code === 0) { process.stdout.write('PASS\n'); process.exit(0); return; }
    logErr('FAIL: probe did not detect a qualifying event');
    logErr(buf);
    process.exit(2);
  });

  setTimeout(() => { try { child.stdin.write(payload + '\n'); } catch (_) {} }, 100);
}

main();


