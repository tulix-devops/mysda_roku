// T26-DEBUG 5: from 8 s after boot, every 12 s, one fake "recording tapped,
// check-purchase refused" round, then a fake /me answer: 1 signedOut, 2 ok,
// 3 neither (old-issuer session / no answer). Each must open its own dialog only
// after the /me answer. Revert from ScScene.brs.before-debug5.
const fs = require('fs');
process.chdir('D:/Roku/mysdatv');
const S = 'C:/Users/njugh/AppData/Local/Temp/claude/418f07bd74d0183a/ec9c373c-2947-4cad-8511-4c8c6ef8c68a/scratchpad/';
const f = 'components/sc/ScScene.brs';
let s = fs.readFileSync(f, 'utf8');
fs.writeFileSync(S + 'ScScene.brs.before-debug5', s);
const nl = s.includes('\r\n') ? '\r\n' : '\n';
const a = 'sub init()';
if (!s.includes(a)) throw new Error('anchor');
s = s.replace(a, a + nl + [
  "    m.dbgStep = 0 ' T26-DEBUG",
  "    m.dbgTimer = CreateObject(\"roSGNode\", \"Timer\") ' T26-DEBUG",
  "    m.dbgTimer.duration = 12 ' T26-DEBUG",
  "    m.dbgTimer.repeat = true ' T26-DEBUG",
  "    m.dbgTimer.observeField(\"fire\", \"dbgRound\") ' T26-DEBUG",
  "    m.dbgTimer.control = \"start\" ' T26-DEBUG"].join(nl));
s = s.replace(/\s*$/, '') + nl + [
  "sub dbgRound() ' T26-DEBUG",
  "    m.dbgStep = m.dbgStep + 1 ' T26-DEBUG",
  "    if m.dbgStep > 3 then m.dbgTimer.control = \"stop\" : return ' T26-DEBUG",
  "    m.pendingPlay = CreateObject(\"roSGNode\", \"ContentNode\") ' T26-DEBUG",
  "    m.meTask = CreateObject(\"roSGNode\", \"ContentNode\") ' T26-DEBUG busy: startMe returns early",
  "    a = CreateObject(\"roSGNode\", \"ScAuthTask\") ' T26-DEBUG",
  "    a.observeField(\"result\", \"onAccessDone\") ' T26-DEBUG",
  "    a.result = { ok: true, reason: \"\", status: 401, access: \"no\", refused: true, kind: \"checkAccess\" } ' T26-DEBUG",
  "    ? \"[T26-DEBUG] round \"; m.dbgStep; \" after access: waitMe=\"; m.waitMe; \" dialog=\"; m.global.openDialog ' T26-DEBUG",
  "    b = CreateObject(\"roSGNode\", \"ScAuthTask\") ' T26-DEBUG",
  "    b.observeField(\"result\", \"onMeDone\") ' T26-DEBUG",
  "    if m.dbgStep = 1 then b.result = { ok: false, reason: \"signedOut\", status: 401, kind: \"me\" } ' T26-DEBUG",
  "    if m.dbgStep = 2 then b.result = { ok: true, reason: \"\", status: 200, kind: \"me\" } ' T26-DEBUG",
  "    if m.dbgStep = 3 then b.result = { ok: false, reason: \"\", status: 0, kind: \"me\" } ' T26-DEBUG",
  "    ? \"[T26-DEBUG] round \"; m.dbgStep; \" after me: waitMe=\"; m.waitMe ' T26-DEBUG",
  "end sub ' T26-DEBUG", ''].join(nl);
fs.writeFileSync(f, s);
console.log('debug5 on');
