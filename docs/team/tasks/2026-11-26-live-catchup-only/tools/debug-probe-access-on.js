// T26-DEBUG 3: run accessFromAnswer (the real function) on sample bodies at
// boot and print each answer. Revert from the .before-debug3 backups.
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
const cases = [
  [200, '{"data":false}', 'true', 'no'],
  [200, '{"data":true}', 'true', 'yes'],
  [200, '{}', 'true', 'yes'],
  [200, '', 'true', 'yes'],
  [204, '', 'true', 'yes'],
  [200, '{"statusCode":200,"data":false}', 'true', 'no'],
  [200, '{"data":"false"}', 'true', 'no'],
  [200, '{"data":{"hasAccess":false}}', 'true', 'yes'],
  [200, '{"statusCode":200,"data":false}', 'false', 'no'],
  [200, '{"statusCode":200,"data":true}', 'false', 'yes'],
  [200, '{"statusCode":200}', 'false', 'yes'],
  [200, '{"data":false}', 'false', 'no'],
  [200, '{"data":true}', 'false', 'yes'],
  [200, '{"statusCode":400}', 'false', 'no'],
  [200, 'not json', 'false', 'error'],
  [401, '{"message":"No access"}', 'true', 'no'],
  [401, '{"message":"Unauthenticated."}', 'true', 'no'],
  [403, '{"message":"Sign in first"}', 'false', 'no'],
  [404, '', 'true', 'no'],
  [500, '', 'true', 'error'],
];
const lines = ['    if m.top.kind = "probeAccess" \' T26-DEBUG',
  '        j = ParseJson("{""data"":false}") \' T26-DEBUG',
  '        ? "[T26-DEBUG] ParseJson false type="; type(j.data); " ScStr="; ScStr(j.data) \' T26-DEBUG'];
for (const [c, b, mys, want] of cases) {
  const bb = b.replace(/"/g, '""');
  lines.push(`        g = accessFromAnswer(${c}, "${bb}", ${mys}) : ? "[T26-DEBUG] probe ${c} ${b.replace(/"/g, "'")} mysda=${mys} -> "; g; " want ${want} "; (g = "${want}") ' T26-DEBUG`);
}
lines.push("        return ' T26-DEBUG", "    end if ' T26-DEBUG");
patch('components/sc/tasks/ScAuthTask.brs', 'sub work()', lines, 'ScAuthTask.brs.before-debug3');
patch('components/sc/ScScene.brs', 'sub init()', [
  "    dbgT = CreateObject(\"roSGNode\", \"ScAuthTask\") ' T26-DEBUG",
  "    dbgT.kind = \"probeAccess\" ' T26-DEBUG",
  "    dbgT.control = \"RUN\" ' T26-DEBUG",
  "    m.dbgProbe = dbgT ' T26-DEBUG"], 'ScScene.brs.before-debug3');
console.log('debug3 on, cases', cases.length);
