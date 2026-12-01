// Copies the Roku's BrightScript console (port 8085) to a file for N seconds.
const net = require('net'); const fs = require('fs');
const [host, out, secs] = [process.argv[2], process.argv[3], Number(process.argv[4] || 600)];
const f = fs.createWriteStream(out);
const s = net.connect(8085, host);
s.on('data', d => f.write(d));
s.on('error', e => { f.write('ERR ' + e.message + '\n'); });
setTimeout(() => { s.destroy(); f.end(); process.exit(0); }, secs * 1000);
