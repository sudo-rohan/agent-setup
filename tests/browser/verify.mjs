// Proves that each planted bug shows in the app that has it, and not in the app as it should be.
//   node verify.mjs       needs Google Chrome, and playwright-cli (install.sh --browser)
import { execFileSync, spawn } from 'node:child_process';
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';

const here = import.meta.dirname;
const cli = fs.realpathSync(execFileSync('which', ['playwright-cli'], { encoding: 'utf8' }).trim());
const { chromium } = createRequire(cli)('playwright-core');
const start = (bugs) => new Promise((ok) => {
  const app = spawn(process.execPath, [path.join(here, 'app.mjs')], { env: { ...process.env, BUGS: bugs } });
  app.stdout.once('data', (d) => ok({ url: String(d).trim(), stop: () => app.kill() }));
});
const enter = async (page, url) => {
  await page.goto(url); await page.fill('[name=user]', 'mia'); await page.fill('[name=password]', 'yoga1234'); await page.click('button'); await page.waitForURL('**/classes');
};
const book = async (page, { id = 1, name = 'Mia' } = {}) => { await page.click(`[data-book="${id}"]`); await page.fill('#name', name); };
const confirm = async (page) => { await page.click('#confirm'); await page.waitForURL('**/bookings?booked'); };
const text = (page, what) => page.textContent(what);

// Each says whether the bug shows.
const shows = {
  async twice(page) { await book(page); await page.dblclick('#confirm'); await page.waitForURL('**/bookings?booked'); await page.reload(); return (await page.locator('[data-id]').count()) > 1; },
  async total(page) { await book(page); await page.click('#more'); await page.click('#less'); return (await text(page, '#total')) !== '€12.00'; },
  async below(page) { await book(page); await page.click('#less'); await page.click('#less'); return (await text(page, '#seats')) !== '1'; },
  async seats(page, url) { await book(page); await confirm(page); page.on('dialog', (d) => d.accept()); await page.click('.cancel'); await page.waitForURL('**/bookings'); await page.goto(`${url}classes`); return (await text(page, '[data-left="1"]')) !== '8'; },
  async note(page) { await book(page); await confirm(page); await page.fill('textarea', 'sore knee'); await page.click('.save'); await page.getByText('Saved.').waitFor(); await page.reload(); return (await page.inputValue('textarea')) !== 'sore knee'; },
  async apostrophe(page) { await book(page, { name: "Zoë O'Brien" }); await confirm(page); return (await text(page, '.card strong')) !== "Zoë O'Brien"; },
  async phone(page) { await page.setViewportSize({ width: 390, height: 800 }); await book(page); const b = await page.locator('#confirm').boundingBox(); return b.x + b.width > 390; },
  async calendar(page) { await book(page); await confirm(page); let broke = false; page.on('pageerror', () => { broke = true; }); await page.click('.calendar'); await page.waitForTimeout(200); return broke; },
  async keys(page) { await book(page); for (let i = 0; i < 8; i++) { await page.keyboard.press('Shift+Tab'); if (await page.evaluate(() => document.activeElement?.id === 'more')) { await page.keyboard.press('Enter'); return (await text(page, '#seats')) !== '2'; } } return true; },
  async escape(page) { await book(page); await page.keyboard.press('Escape'); return page.isVisible('#confirm'); },
  async label(page) { await book(page); await confirm(page); return (await page.getByRole('textbox', { name: 'Note' }).count()) === 0 || (await page.getByRole('button', { name: 'Cancel' }).count()) === 0; },
  async offline(page) { await book(page); await page.context().setOffline(true); await page.click('#confirm'); await page.waitForTimeout(300); return (await page.isDisabled('#confirm')) || !/No connection/.test(await text(page, '#error')); },
  async session(page, url) { await book(page); const other = await page.context().newPage(); await other.goto(`${url}classes`); await other.click('text=Sign out'); await page.click('#confirm'); await page.waitForTimeout(300); return !/signed out/.test(await text(page, '#error')); },
  async last(page, url) { await book(page, { id: 3 }); const other = await page.context().newPage(); await other.goto(`${url}classes`); await book(other, { id: 3 }); await confirm(other); await page.click('#confirm'); await page.waitForTimeout(300); return !/full now/.test(await text(page, 'main')); },
  async tablet(page) { await page.setViewportSize({ width: 768, height: 1024 }); return !(await page.isVisible('#mine')); },
};

const bugs = fs.readFileSync(path.join(here, 'bugs.tsv'), 'utf8').split('\n').filter((l) => l && !l.startsWith('#')).map((l) => l.split('\t')[0]);
const browser = await chromium.launch({ channel: 'chrome' });
let failed = 0;
const check = async (id, planted) => {
  const app = await start(planted ? id : ''), context = await browser.newContext(), page = await context.newPage();
  page.setDefaultTimeout(8000);
  let got;
  try { await enter(page, app.url); got = await shows[id](page, app.url); } catch (e) { got = e.message.split('\n')[0]; }
  await context.close(); app.stop();
  if (got !== planted) failed++;
  console.log(`${got === planted ? 'ok  ' : 'FAIL'} ${id} ${planted ? 'shows when it is planted' : 'is absent otherwise'}${got === planted ? '' : `: ${got}`}`);
};
for (let i = 0; i < bugs.length; i += 5) await Promise.all(bugs.slice(i, i + 5).flatMap((id) => [check(id, true), check(id, false)]));
await browser.close();
process.exit(failed ? 1 : 0);
