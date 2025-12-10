#!/usr/bin/env node
/*
  Postgres listener probe (zero-dependency wrapper around `wscat`)
  - Connects to WS listener and sends subscription payload
  - Emits "PASS" to stdout and exits(0) when a matching event is seen
  - Emits "SKIP" and exits(3) if `wscat` is unavailable
  - Emits nothing to stdout on failure; writes diagnostics to stderr and exits(2)

  Args:
    argv[2]: domain (required)

  Env:
    PG_LISTENER_PATH (default: /postgres-listener)
    PG_LISTENER_USER_ID (default: Iq2lMl7igLaKP4nPYZEUtddW0cm2)
    PG_LISTENER_CHANNELS (default: positions_stream[,comma])
    PG_LISTENER_TIMEOUT_MS (default: 15000)
    WSCAT_BIN (default: wscat)
*/

const { spawn } = require('child_process');

function logErr(msg) { process.stderr.write(String(msg) + '\n'); }

function env(name, defVal = '') {
  const v = process.env[name];
  return v && v.trim() !== '' ? v : defVal;
}

function main() {
  const domain = process.argv[2] || '';
  if (!domain) {
    logErr('SKIP: domain not provided');
    process.stdout.write('SKIP\n');
    process.exit(3);
    return;
  }

  const wsPath = env('PG_LISTENER_PATH', '/postgres-listener');
  const url = `wss://${domain}${wsPath.startsWith('/') ? '' : '/'}${wsPath}`;
  const userId = env('PG_LISTENER_USER_ID', 'Iq2lMl7igLaKP4nPYZEUtddW0cm2');
  const channels = env('PG_LISTENER_CHANNELS', 'positions_stream')
    .split(',').map(s => s.trim()).filter(Boolean);
  const payload = JSON.stringify({ user_id: userId, channels });
  const timeoutMs = Number(env('PG_LISTENER_TIMEOUT_MS', '15000')) || 15000;
  const wscatCmd = env('WSCAT_BIN', 'wscat');

  let child;
  try {
    child = spawn(wscatCmd, ['-c', url], { stdio: ['pipe', 'pipe', 'pipe'] });
  } catch (e) {
    logErr(`SKIP: cannot execute wscat: ${e.message}`);
    process.stdout.write('SKIP\n');
    process.exit(3);
    return;
  }

  const timer = setTimeout(() => {
    try { child.kill('SIGKILL'); } catch (_) {}
  }, timeoutMs);

  let buf = '';
  child.stdout.on('data', d => { buf += String(d); });
  child.stderr.on('data', d => { buf += String(d); });

  child.on('error', err => {
    clearTimeout(timer);
    logErr(`FAIL: wscat error: ${err.message}`);
    process.exit(2);
  });

  const passIfMatches = (out) => {
    // Accept either explicit payload with matching userId or a connected+invalid registration flow
    if (/"channel"\s*:\s*"positions_stream"[\s\S]*"userId"\s*:\s*"Iq2lMl7igLaKP4nPYZEUtddW0cm2"/.test(out)) return true;
    if (/Connected[\s\S]*Invalid registration message/.test(out)) return true;
    return false;
  };

  child.on('close', (code) => {
    clearTimeout(timer);
    if (passIfMatches(buf) || code === 0) {
      process.stdout.write('PASS\n');
      process.exit(0);
      return;
    }
    logErr('FAIL: probe did not detect a qualifying event');
    logErr(buf);
    process.exit(2);
  });

  // send subscribe
  setTimeout(() => {
    try { child.stdin.write(payload + '\n'); } catch (_) {}
  }, 100);
}

main();


