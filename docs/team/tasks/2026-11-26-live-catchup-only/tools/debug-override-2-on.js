// T26-DEBUG 2: rights = yes at once, and the scene's catch-up gate let through,
// to watch Back-after-Next highlighting on the device. Revert from the backups.
const fs = require('fs');
process.chdir('D:/Roku/mysdatv');
const S = 'C:/Users/njugh/AppData/Local/Temp/claude/418f07bd74d0183a/ec9c373c-2947-4cad-8511-4c8c6ef8c68a/scratchpad/';
function patch(f, a, add, bak) {
  let s = fs.readFileSync(f, 'utf8');
  fs.writeFileSync(S + bak, s);
  const nl = s.includes('\r\n') ? '\r\n' : '\n';
  a = a.replace(/\n/g, nl);
  if (!s.includes(a)) throw new Error('anchor ' + f);
  s = s.replace(a, a + nl + add.join(nl));
  fs.writeFileSync(f, s);
}
patch('components/sc/ScPlayer.brs', 'function canWatchRecordings() as boolean',
  ["    return true ' T26-DEBUG"], 'ScPlayer.brs.before-debug2');
patch('components/sc/ScScene.brs', 'sub onPlayItem()\n    item = m.global.playItem\n    if item = invalid then return',
  ["    if item.scKind = \"catchup\" then m.global.catchupAccess = \"yes\" ' T26-DEBUG"], 'ScScene.brs.before-debug2');
console.log('debug2 on');
