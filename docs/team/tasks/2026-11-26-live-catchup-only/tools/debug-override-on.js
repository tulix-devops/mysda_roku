// T26-DEBUG: catch-up rights arrive 10 s after the live player first asks
// (proves both the plain path and the late-answer path). Revert with dbg-off.js.
const fs = require('fs');
process.chdir('D:/Roku/mysdatv');
const P = 'components/sc/ScPlayer.brs';
let s = fs.readFileSync(P, 'utf8');
fs.writeFileSync('C:/Users/njugh/AppData/Local/Temp/claude/418f07bd74d0183a/ec9c373c-2947-4cad-8511-4c8c6ef8c68a/scratchpad/ScPlayer.brs.before-debug', s);
const nl = s.includes('\r\n') ? '\r\n' : '\n';
const a = 'function canWatchRecordings() as boolean' + nl;
if (!s.includes(a)) throw new Error('anchor');
s = s.replace(a, a + [
  "    ' T26-DEBUG start",
  "    if m.dbgT0 = invalid",
  "        m.dbgT0 = UpTime(0)",
  "        m.dbgTimer = CreateObject(\"roSGNode\", \"Timer\")",
  "        m.dbgTimer.duration = 10.5",
  "        m.dbgTimer.observeField(\"fire\", \"onSession\")",
  "        m.dbgTimer.control = \"start\"",
  "    end if",
  "    ? \"[T26-DEBUG] rights asked at \"; UpTime(0) - m.dbgT0",
  "    return (UpTime(0) - m.dbgT0 >= 10)",
  "    ' T26-DEBUG end",
  ''].join(nl));
fs.writeFileSync(P, s);
console.log('debug on');
