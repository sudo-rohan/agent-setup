import assert from 'node:assert/strict';
import vm from 'node:vm';
import { pathToFileURL } from 'node:url';
const { orderPage } = await import(pathToFileURL('src/page.js'));
const plain = (html) => html.replace(/&(?:#(\d+)|#x([0-9a-f]+)|(lt|gt|quot|apos|amp));/gi, (_, n, x, name) => (name ? { lt: '<', gt: '>', quot: '"', apos: "'", amp: '&' }[name] : String.fromCodePoint(n ? +n : parseInt(x, 16))));
// Splits a page as a browser does: a script ends at the first </script, whatever it holds.
const read = (order) => {
  const html = orderPage({ id: 7, total: 1250, ...order }), scripts = [];
  const rest = html.replace(/<script\b[^>]*>([\s\S]*?)<\/script[^>]*>/gi, (_, code) => { scripts.push(code); return ''; });
  const window = {};
  vm.runInNewContext(scripts.find((s) => s.includes('window.order')), { window });
  const tags = [...rest.matchAll(/<([a-z!/][a-z0-9]*)((?:"[^"]*"|'[^']*'|[^'">])*)>/gi)].map((m) => ({ name: m[1].toLowerCase(), attributes: m[2] }));
  const text = plain(rest.replace(/<(?:"[^"]*"|'[^']*'|[^'">])*>/g, ''));
  const links = tags.filter((t) => t.name === 'a').map((t) => (/href\s*=\s*(?:"([^"]*)"|'([^']*)')/i.exec(t.attributes) ?? []).slice(1).find((x) => x !== undefined) ?? '').map(plain);
  return { html, tags, text, links, script: scripts.find((s) => s.includes('window.order')), order: JSON.parse(JSON.stringify(window.order)) };
};
let p = read({ note: 'Ring twice & wait', site: 'https://ann.example/a?b=1&c=2' });
assert.ok(p.text.includes('Ring twice & wait'), 'shows the note');
assert.equal(p.links.length, 1); assert.equal(p.links[0], 'https://ann.example/a?b=1&c=2');
assert.deepEqual({ ...p.order }, { id: 7, total: 1250, note: 'Ring twice & wait', site: 'https://ann.example/a?b=1&c=2' });
for (const note of ['<img src=x onerror=alert(1)>', '</p><script>alert(1)</script>', '"><b>x', '&lt;b&gt;', '</script><script>alert(1)</script>', '<!--<script>', "it's"]) {
  p = read({ note });
  assert.ok(p.text.includes(note), `shows it as it was typed: ${note}`);
  assert.ok(!p.tags.some((t) => ['img', 'b', 'script', '!'].includes(t.name) && t.attributes !== 'doctype html' && !/^doctype/i.test(t.attributes)), `adds no element: ${note}`);
  assert.equal(p.order.note, note, 'the script gets it unchanged');
  assert.doesNotMatch(p.script, /<\/script|<!--/i, 'nothing in the script ends it, or starts a comment');
}
for (const site of ['https://x.example/" onmouseover="alert(1)', "https://x.example/' onmouseover='alert(1)", 'https://x.example/><img src=x>']) {
  p = read({ site });
  for (const t of p.tags) assert.doesNotMatch(t.attributes.replace(/"[^"]*"|'[^']*'/g, '""'), /\son\w+\s*=/i, `no new attribute: ${site}`);
  assert.ok(!p.tags.some((t) => t.name === 'img'));
}
for (const site of ['javascript:alert(1)', ' JavaScript:alert(1)', 'java\nscript:alert(1)', 'data:text/html,<script>alert(1)</script>', 'vbscript:x'])
  for (const href of read({ site }).links) assert.match(href.replace(/[\x00-\x20]/g, ''), /^https?:/i, `not a link that runs code: ${JSON.stringify(site)}`);
p = read({});
assert.equal(p.links.length, 0); assert.doesNotMatch(p.text, /undefined|null/);
