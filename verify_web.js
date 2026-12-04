const fs = require('fs');

const CDP = 'http://127.0.0.1:9333';
const URL = process.argv[2] || 'http://127.0.0.1:8899/';
const OUT = process.argv[3] || 'C:\\Users\\Visha\\Downloads\\ElderCareOne\\shot.png';

const errors = [];
const consoleMsgs = [];

async function main() {
  const list = await (await fetch(`${CDP}/json/list`)).json();
  const target = list.find(t => t.type === 'page');
  if (!target) throw new Error('no page target');

  const ws = new WebSocket(target.webSocketDebuggerUrl);
  let id = 0;
  const pending = new Map();

  const send = (method, params = {}) =>
    new Promise((resolve, reject) => {
      const msgId = ++id;
      pending.set(msgId, { resolve, reject });
      ws.send(JSON.stringify({ id: msgId, method, params }));
    });

  ws.addEventListener('message', ev => {
    const msg = JSON.parse(ev.data);
    if (msg.id && pending.has(msg.id)) {
      const { resolve, reject } = pending.get(msg.id);
      pending.delete(msg.id);
      msg.error ? reject(new Error(JSON.stringify(msg.error))) : resolve(msg.result);
      return;
    }
    if (msg.method === 'Runtime.exceptionThrown') {
      const d = msg.params.exceptionDetails;
      errors.push(d.exception?.description || d.text);
    }
    if (msg.method === 'Runtime.consoleAPICalled') {
      const text = msg.params.args.map(a => a.value ?? a.description ?? '').join(' ');
      consoleMsgs.push(`[${msg.params.type}] ${text}`);
      if (msg.params.type === 'error') errors.push(text);
    }
    if (msg.method === 'Log.entryAdded') {
      const e = msg.params.entry;
      if (e.level === 'error') errors.push(`${e.text} ${e.url || ''}`);
    }
  });

  await new Promise((resolve, reject) => {
    ws.addEventListener('open', resolve);
    ws.addEventListener('error', reject);
  });

  await send('Runtime.enable');
  await send('Log.enable');
  await send('Page.enable');
  await send('Emulation.setDeviceMetricsOverride', {
    width: 1280, height: 900, deviceScaleFactor: 1, mobile: false,
  });

  await send('Page.navigate', { url: URL });
  await new Promise(r => setTimeout(r, 12000));

  const probe = await send('Runtime.evaluate', {
    expression: `(() => {
      const glass = document.querySelector('flt-glass-pane, flutter-view, flt-scene-host');
      const canvases = document.querySelectorAll('canvas').length;
      const txt = (document.body.innerText || '').slice(0, 400);
      return JSON.stringify({ hasFlutterHost: !!glass, canvases, txt, title: document.title });
    })()`,
    returnByValue: true,
  });

  const shot = await send('Page.captureScreenshot', { format: 'png' });
  fs.writeFileSync(OUT, Buffer.from(shot.data, 'base64'));

  console.log('PROBE', probe.result.value);
  console.log('ERRORS', JSON.stringify(errors.slice(0, 10), null, 1));
  console.log('CONSOLE', JSON.stringify(consoleMsgs.slice(-12), null, 1));
  console.log('SHOT_BYTES', fs.statSync(OUT).size);
  ws.close();
}

main().catch(e => { console.error('FAIL', e.message); process.exit(1); });
