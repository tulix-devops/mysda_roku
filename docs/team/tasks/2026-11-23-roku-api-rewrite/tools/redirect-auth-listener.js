// T16: does Roku's roUrlTransfer forward a custom Authorization header (and a
// Cookie header) across a 303 to another host and port?
// A = :8771 answers 303 -> http://<ip>.nip.io:8772/landed (a different hostname
// AND port). B = :8772 logs the headers that arrive. The Roku sends a dummy
// sentinel, never a real token. Run: node redirect-auth-listener.js <lan-ip>
const http = require('http');
const ip = process.argv[2];
if (!ip) { console.error('usage: node redirect-auth-listener.js <lan-ip>'); process.exit(1); }
http.createServer((req, res) => {
  console.log(`[A:8771] ${req.method} ${req.url} auth=${req.headers.authorization || '-'} cookie=${req.headers.cookie || '-'}`);
  res.writeHead(303, { Location: `http://${ip}.nip.io:8772/landed`, 'Set-Cookie': 't16a=fromA; Path=/' });
  res.end();
}).listen(8771, '0.0.0.0');
http.createServer((req, res) => {
  console.log(`[B:8772] ${req.method} ${req.url} host=${req.headers.host} auth=${req.headers.authorization || '-'} cookie=${req.headers.cookie || '-'} x-t16=${req.headers['x-t16'] || '-'}`);
  res.writeHead(200, { 'Content-Type': 'application/json' });
  res.end('{"landed":true}');
}).listen(8772, '0.0.0.0');
console.log('listening on 8771 (redirector) and 8772 (landing)');
