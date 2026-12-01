// T16: does an Account body text fit its label (width 860 px at 1080p,
// PlusJakartaSans-SemiBold 27 px)? Uses the app's own advance table from
// source/ScMetrics.brs (tenths of a px at 100 px) and a greedy word wrap.
// Calibration: the signed-out text that showed 2 lines + an ellipsis on the
// device (screenshot 10) must come out as 3 lines here.
// Run: node account-text-fit.js <repo>
const fs = require('fs');
const src = fs.readFileSync(process.argv[2] + '/source/ScMetrics.brs', 'utf8');
const block = src.slice(src.indexOf('function ScJakartaSemiAdvances'));
const nums = block.slice(block.indexOf('['), block.indexOf(']')).match(/\d+/g).map(Number);
const w = (s) => [...s].reduce((t, ch) => { const c = ch.charCodeAt(0); return t + (c >= 32 && c <= 126 ? nums[c - 32] : nums[110 - 32]); }, 0) * 27 / 1000;
const lines = (text, width = 860) => {
  let n = 1, cur = '';
  for (const word of text.split(' ')) {
    const tryLine = cur ? cur + ' ' + word : word;
    if (w(tryLine) > width && cur) { n++; cur = word; } else cur = tryLine;
  }
  return n;
};
const who = 'Logged in as Nino (nd@example.com). ';
const cases = {
  'signed out, OLD (device: 2 lines + ...)': 'Catch-up keeps 21 days of every channel. Subscribe at apps.mysdatv.com, then log in here with the same email and password.',
  'signed out, NEW': 'Catch-up keeps 21 days of every channel. Subscribe at apps.mysdatv.com, then log in here.',
  'signed in, no access, CURRENT': who + "Catch-up isn't on this account yet: subscribe at apps.mysdatv.com, or donate with the code below.",
  'signed in, no access, SHORT': who + 'No catch-up on this account yet: subscribe at apps.mysdatv.com or donate below.',
  'signed in, unknown (device: 2 lines)': who + 'Catch-up is checked the first time you play a recording.',
};
for (const [k, t] of Object.entries(cases)) console.log(`${lines(t)} line(s)  ${k}`);

// Review N8: the status now comes FIRST and "Logged in as <name or email>."
// last, so the status must fit the two device lines on its own; only the
// tail may be cut for a long account.
const statuses = {
  unknown: 'Catch-up is checked the first time you play a recording.',
  yes: 'Catch-up is on this account: 21 days of every channel.',
  no: 'No catch-up on this account yet: subscribe at apps.mysdatv.com or donate below.',
};
const accounts = ['Nino', 'maria.gonzalez1987@gmail.com', 'Bartholomew-Alexander Montgomery-Smythe', 'christopher.alexander.johnson-williams@protonmail.com'];
console.log('\nN8 layout (status first):');
for (const [k, s] of Object.entries(statuses)) {
  const alone = lines(s);
  const worst = Math.max(...accounts.map(a => lines(s + ' Logged in as ' + a + '.')));
  console.log(`${k}: status alone ${alone} line(s) ${alone <= 2 ? 'OK' : 'TOO LONG'}; with the longest account ${worst} line(s) (only the tail is cut past 2)`);
}
