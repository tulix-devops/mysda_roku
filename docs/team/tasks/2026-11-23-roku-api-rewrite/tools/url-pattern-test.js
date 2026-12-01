// T16 review N4: the whole-URL patterns ScSiteTask uses for links.app and the
// donate page_url. Same patterns as the BrightScript (roRegex is PCRE; these
// use only classes, groups and anchors, which read the same in JS).
const app = /^https:\/\/([a-z0-9-]+[.])*mysdatv[.]com(\/[A-Za-z0-9._\/-]*)?$/;
const don = /^https:\/\/mysda[.]itulix[.]com(\/[A-Za-z0-9._\/-]*)?$/;
const cases = [
  ['https://apps.mysdatv.com/', app, true],
  ['https://mysdatv.com', app, true],
  ['https://evil.example.mysdatv.com/', app, true], // a real subdomain of mysdatv.com
  ['https://evil.example\\.mysdatv.com', app, false], // the review's backslash trap
  ['https://evil.com/x.mysdatv.com', app, false],
  ['https://apps.mysdatv.com.evil.com/', app, false],
  ['https://u@apps.mysdatv.com/', app, false],
  ['http://apps.mysdatv.com/', app, false],
  ['https://apps.mysdatv.com/?a=1', app, false],
  ['https://apps.mysdatv.com:8443/', app, false],
  ['https://mysda.itulix.com/donate', don, true],
  ['https://mysda.itulix.com.evil.com/donate', don, false],
  ['https://mysda.itulix.com/donate#x', don, false],
  ['https://mysda.itulix.com:444/donate', don, false],
  ['https://mysda.itulix.com\\@evil.com/donate', don, false],
];
let ok = 0;
for (const [u, re, want] of cases) {
  const got = re.test(u);
  if (got === want) ok++; else console.log('FAIL', JSON.stringify(u), 'got', got);
}
console.log(`${ok}/${cases.length} cases as expected`);
