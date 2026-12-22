// Uploads release files in parallel: GitHub limits the speed of a single connection.
// TOK=<token> node tools/upload.js <assets url> <files...>
const fs = require('fs'), https = require('https'), path = require('path');
const [, , url, ...files] = process.argv;
const auth = { Authorization: 'Bearer ' + process.env.TOK, 'User-Agent': 'starless-dawn-release' };
const sent = {}, total = files.reduce((n, f) => n + fs.statSync(f).size, 0);

const send = f => new Promise((ok, bad) => {
  const src = fs.createReadStream(f, { highWaterMark: 1 << 18 });
  const r = https.request(url + '?name=' + encodeURIComponent(path.basename(f)), {
    method: 'POST', headers: { ...auth, 'Content-Type': 'application/octet-stream', 'Content-Length': fs.statSync(f).size },
  }, q => {
    let s = ''; q.on('data', d => s += d);
    q.on('end', () => q.statusCode === 201 ? ok() : bad(new Error(path.basename(f) + ': ' + q.statusCode + ' ' + s.slice(0, 200))));
  });
  r.on('socket', s => sent[f] = s);
  r.setTimeout(120000, () => r.destroy(new Error('timeout')));
  r.on('error', e => { src.destroy(); bad(e); });
  src.pipe(r);
});

const timer = setInterval(() => {
  const n = Object.values(sent).reduce((a, s) => a + s.bytesWritten, 0);
  console.log(`${(n / 1e6).toFixed(0)} of ${(total / 1e6).toFixed(0)} MB`);
}, 30000);

Promise.all(files.map(f => send(f).then(() => console.log('uploaded ' + path.basename(f)))))
  .then(() => { clearInterval(timer); process.exit(0); }, e => { console.error(String(e.message)); process.exit(1); });
