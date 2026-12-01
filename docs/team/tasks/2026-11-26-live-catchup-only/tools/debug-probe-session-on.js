// T26-DEBUG 4: probe 3 (accessFromAnswer on samples) plus, 8 s after boot,
// two fake check-purchase results fed to ScScene onAccessDone: refused=true must
// call startMe and not crash; an "unauthorized" result with refused=false must not
// call startMe. Revert from the .before-debug3 backups.
const fs = require('fs');
process.chdir('D:/Roku/mysdatv');
const S = 'C:/Users/njugh/AppData/Local/Temp/claude/418f07bd74d0183a/ec9c373c-2947-4cad-8511-4c8c6ef8c68a/scratchpad/';
require(S + 'dbg3-on.js');
const f = 'components/sc/ScScene.brs';
let s = fs.readFileSync(f, 'utf8');
const nl = s.includes('\r\n') ? '\r\n' : '\n';
function ins(a, add) { a = a.replace(/\n/g, nl); if (!s.includes(a)) throw new Error('anchor ' + a); s = s.replace(a, a + nl + add.join(nl)); }
ins('    m.dbgProbe = dbgT \' T26-DEBUG', [
  "    m.dbgTimer = CreateObject(\"roSGNode\", \"Timer\") ' T26-DEBUG",
  "    m.dbgTimer.duration = 8 ' T26-DEBUG",
  "    m.dbgTimer.observeField(\"fire\", \"dbgFake\") ' T26-DEBUG",
  "    m.dbgTimer.control = \"start\" ' T26-DEBUG"]);
ins('sub startMe()', ["    ? \"[T26-DEBUG] startMe called\" ' T26-DEBUG"]);
s = s.replace(/\s*$/, '') + nl + [
  "sub dbgFake() ' T26-DEBUG",
  "    ? \"[T26-DEBUG] fake 1: access no, status 401, refused true\" ' T26-DEBUG",
  "    a = CreateObject(\"roSGNode\", \"ScAuthTask\") ' T26-DEBUG",
  "    a.observeField(\"result\", \"onAccessDone\") ' T26-DEBUG",
  "    a.result = { ok: true, reason: \"\", status: 401, access: \"no\", refused: true, kind: \"checkAccess\" } ' T26-DEBUG",
  "    ? \"[T26-DEBUG] fake 1 done; catchupAccess=\"; m.global.catchupAccess ' T26-DEBUG",
  "    m.meTask = invalid ' T26-DEBUG",
  "    ? \"[T26-DEBUG] fake 2: access unauthorized, status 0, refused false\" ' T26-DEBUG",
  "    b = CreateObject(\"roSGNode\", \"ScAuthTask\") ' T26-DEBUG",
  "    b.observeField(\"result\", \"onAccessDone\") ' T26-DEBUG",
  "    b.result = { ok: false, reason: \"\", status: 0, access: \"unauthorized\", refused: false, kind: \"checkAccess\" } ' T26-DEBUG",
  "    ? \"[T26-DEBUG] fake 2 done; catchupAccess=\"; m.global.catchupAccess ' T26-DEBUG",
  "end sub ' T26-DEBUG", ''].join(nl);
fs.writeFileSync(f, s);
console.log('debug4 on');
