// A small app for booking yoga classes, for measuring crew:tester. Needs only Node.
//   node app.mjs [port]              as it should be
//   BUGS=all node app.mjs            with every bug in bugs.tsv
//   BUGS=twice,total node app.mjs    with some of them
// Prints its address. Keeps everything in memory. Sign in as mia, with the password yoga1234.
import http from 'node:http';
import { randomUUID } from 'node:crypto';

const on = new Set((process.env.BUGS ?? '').split(','));
const bug = (id) => on.has('all') || on.has(id);
const classes = [
  { id: 1, name: 'Morning flow', when: 'Monday 07:30', price: 1200, seats: 8 },
  { id: 2, name: 'Slow stretch', when: 'Tuesday 18:00', price: 1550, seats: 5 },
  { id: 3, name: 'Headstands for beginners', when: 'Friday 20:00', price: 2000, seats: 1 },
];
const sessions = new Set();
let bookings = [], lastId = 0;
const left = (c) => c.seats - bookings.filter((b) => b.classId === c.id && (!b.cancelled || bug('seats'))).reduce((n, b) => n + b.seats, 0);
const escape = (s) => String(s).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const euro = (cents) => `€${(cents / 100).toFixed(2)}`;
const seats = (n) => `${n} ${n === 1 ? 'seat' : 'seats'}`;
const tooLong = (name, note) => (name.length > 60 ? 'A name can have at most 60 characters.' : note.length > 300 ? 'A note can have at most 300 characters.' : '');

const style = `
*{box-sizing:border-box} body{font:16px/1.5 system-ui;margin:0;color:#222;background:#fff} header{display:flex;flex-wrap:wrap;gap:16px;align-items:center;padding:12px 16px;background:#234;color:#fff}
header a{color:#fff} header form{margin-left:auto} main{max-width:760px;margin:0 auto;padding:16px} .card{border:1px solid #bbb;border-radius:8px;padding:12px 16px;margin:12px 0}
button,.b{font:inherit;padding:8px 14px;border:1px solid #234;border-radius:6px;background:#234;color:#fff;cursor:pointer;display:inline-block} button.plain,.plain{background:#fff;color:#234} button:disabled{opacity:.6;cursor:default}
:focus-visible{outline:3px solid #e80;outline-offset:2px} input,textarea{font:inherit;width:100%;padding:8px;border:1px solid #777;border-radius:6px} label{display:block;margin:10px 0} .row{display:flex;gap:10px;align-items:center;flex-wrap:wrap;margin:10px 0}
dialog,.box{width:min(440px,calc(100vw - 32px));border:1px solid #234;border-radius:10px;padding:16px} dialog::backdrop{background:#0008} .box{position:fixed;top:60px;left:50%;transform:translateX(-50%);background:#fff;z-index:2;max-height:calc(100vh - 80px);overflow:auto}
.error{color:#a00;min-height:1.5em;margin:6px 0} .ok{color:#060}
${bug('phone') ? '@media(max-width:600px){#confirm{position:relative;left:78vw}.box,dialog{overflow:hidden}}' : ''}
${bug('tablet') ? '@media(min-width:650px) and (max-width:950px){#mine{display:none}}' : ''}`;

const page = (title, body, signedIn = true) => `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${title} - Studio</title><link rel="icon" href="data:,"><style>${style}</style></head><body>
${signedIn ? `<header><strong>Studio</strong><nav><a href="/classes">Classes</a> &nbsp; <a href="/bookings" id="mine">My bookings</a></nav><form method="post" action="/sign-out"><button class="plain">Sign out</button></form></header>` : ''}
<main><h1>${title}</h1>${body}</main></body></html>`;

// Sends something and says what came of it, also if there is no connection or the user is signed out.
const call = `
async function call(path, body) {
  let answer;
  try { answer = await fetch(path, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) }); }
  catch { throw new Error('No connection. Nothing was changed. Please try again.'); }
  if (answer.status === 401) { const e = new Error('You are signed out. Nothing was changed.'); e.signedOut = true; throw e; }
  const data = await answer.json();
  if (!answer.ok) throw new Error(data.error);
  return data;
}
function show(el, e) { el.textContent = e.message + ' '; if (e.signedOut) { const a = document.createElement('a'); a.href = '/'; a.textContent = 'Sign in'; el.append(a); } }`;

const signIn = (error = '') => page('Sign in', `<form method="post" action="/sign-in"><label>User name <input name="user" autocomplete="username" required></label><label>Password <input name="password" type="password" autocomplete="current-password" required></label><p class="error" role="alert">${error}</p><button>Sign in</button></form>`, false);

const step = (id, name, sign) => (bug('keys') ? `<span class="b plain" id="${id}">${sign}</span>` : `<button type="button" class="plain" id="${id}" aria-label="${name}">${sign}</button>`);
const classesPage = () => page('Classes', `
<p>Choose a class. You pay at the studio.</p>
${classes.map((c) => `<section class="card"><h2>${c.name}</h2><p>${c.when}, ${euro(c.price)} a seat. <span data-left="${c.id}">${left(c)}</span> ${left(c) === 1 ? 'seat' : 'seats'} left.</p>
<button data-book="${c.id}" aria-label="Book ${c.name}" ${left(c) < 1 ? 'disabled' : ''}>${left(c) < 1 ? 'Full' : 'Book'}</button></section>`).join('')}
<${bug('escape') ? 'div class="box" hidden' : 'dialog'} id="box" aria-labelledby="what"><form id="form" novalidate><h2 id="what"></h2>
<div class="row"><span>Seats</span> ${step('less', 'One seat less', '−')} <output id="seats" aria-live="polite">1</output> ${step('more', 'One seat more', '+')} <span>Total: <strong id="total"></strong></span></div>
<label>Name on the booking <input id="name"></label><label>Note for the teacher (optional) <textarea id="note"></textarea></label>
<p class="error" id="error" role="alert"></p><div class="row"><button id="confirm">Confirm booking</button> ${bug('escape') ? '<span class="b plain" id="close">Close</span>' : '<button type="button" class="plain" id="close">Close</button>'}</div></form></${bug('escape') ? 'div' : 'dialog'}>
<script>${call}
const classes = ${JSON.stringify(classes.map((c) => ({ ...c, left: left(c) })))}, $ = (id) => document.getElementById(id), box = $('box');
let now, seats, busy = false;
const euro = (cents) => '€' + (cents / 100).toFixed(2);
const draw = (fewer) => { $('error').textContent = ''; $('seats').textContent = seats; ${bug('total') ? 'if (!fewer) ' : ''}$('total').textContent = euro(seats * now.price); };
const close = () => { ${bug('escape') ? 'box.hidden = true' : 'box.close()'}; };
for (const b of document.querySelectorAll('[data-book]')) b.onclick = () => {
  now = classes.find((c) => c.id == b.dataset.book); seats = 1;
  $('what').textContent = 'Book ' + now.name; $('name').value = $('note').value = $('error').textContent = ''; draw();
  ${bug('escape') ? 'box.hidden = false' : 'box.showModal()'};
};
$('less').onclick = () => { if (${bug('below') ? 'true' : 'seats > 1'}) { seats--; draw(true); } };
$('more').onclick = () => { if (seats < now.left) { seats++; draw(); } else $('error').textContent = now.left === 1 ? 'There is only 1 seat left.' : 'There are only ' + now.left + ' seats left.'; };
$('close').onclick = close;
$('form').onsubmit = async (e) => {
  e.preventDefault();
  if (busy) return;
  if (!$('name').value.trim()) { $('error').textContent = 'Please fill in a name.'; $('name').focus(); return; }
  ${bug('twice') ? '' : 'busy = true; $("confirm").disabled = true;'}
  $('confirm').textContent = 'Booking…'; $('error').textContent = '';
  try { await call('/api/book', { classId: now.id, seats, name: $('name').value, note: $('note').value }); location.href = '/bookings?booked'; return; }
  catch (e) {
    ${bug('session') ? "if (e.signedOut) { $('error').textContent = ''; $('confirm').textContent = 'Booked!'; return; }" : ''}
    ${bug('offline') ? "if (/connection/.test(e.message)) { busy = true; $('confirm').disabled = true; return; }" : ''}
    show($('error'), e);
  }
  busy = false; $('confirm').disabled = false; $('confirm').textContent = 'Confirm booking';
};
</script>`);

const bookingsPage = (booked) => {
  const mine = bookings.filter((b) => !b.cancelled);
  return page('My bookings', `${booked ? '<p class="ok" role="status">Your booking is confirmed.</p>' : ''}
${mine.length ? '' : '<p>You have no bookings. <a href="/classes">See the classes</a></p>'}
${mine.map((b) => { const c = classes.find((k) => k.id === b.classId); return `<section class="card" data-id="${b.id}"><h2>${c.name}</h2><p>${c.when}. ${seats(b.seats)} for <strong>${escape(b.name)}</strong>, ${euro(b.seats * c.price)} in all.</p>
<label>${bug('label') ? '' : 'Note for the teacher '}<textarea>${escape(b.note)}</textarea></label><p class="error" role="alert"></p>
<div class="row"><button class="save">Save note</button> <button class="plain calendar">Add to calendar</button> <button class="plain cancel">${bug('label') ? '<svg width="16" height="16" viewBox="0 0 16 16"><path d="M2 2l12 12M14 2L2 14" stroke="#234" stroke-width="2"/></svg>' : 'Cancel booking'}</button></div></section>`; }).join('')}
<script>${call}
for (const card of document.querySelectorAll('[data-id]')) {
  const id = +card.dataset.id, error = card.querySelector('.error'), text = card.querySelector('textarea');
  const say = (words) => { error.className = 'error ok'; error.textContent = words; };
  const run = async (button, f) => { button.disabled = true; error.className = 'error'; error.textContent = ''; try { await f(); } catch (e) { show(error, e); } button.disabled = false; };
  card.querySelector('.save').onclick = (e) => run(e.target, async () => { await call('/api/note', { id, note: text.value }); say('Saved.'); });
  card.querySelector('.cancel').onclick = (e) => { if (confirm('Cancel this booking?')) run(e.currentTarget, async () => { await call('/api/cancel', { id }); location.href = '/bookings'; }); };
  card.querySelector('.calendar').onclick = () => { ${bug('calendar') ? 'calendarFile(id).download();' : `const a = document.createElement('a'); a.href = '/calendar/' + id + '.ics'; a.download = 'class.ics'; a.click(); say('The calendar file is in your downloads.');`} };
}
</script>`);
};

const read = (req) => new Promise((ok) => { let s = ''; req.on('data', (d) => { s += d; }); req.on('end', () => ok(s)); });
const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://app'), sid = /sid=([^;]+)/.exec(req.headers.cookie ?? '')?.[1], signedIn = sessions.has(sid);
  const send = (code, body, type = 'text/html; charset=utf-8', more = {}) => { res.writeHead(code, { 'content-type': type, 'cache-control': 'no-store', ...more }); res.end(body); };
  const json = (code, body) => send(code, JSON.stringify(body), 'application/json');
  const go = (to, more) => send(303, '', 'text/plain', { location: to, ...more });
  const body = req.method === 'POST' ? await read(req) : '';
  if (url.pathname === '/sign-in') {
    const form = new URLSearchParams(body);
    if ((form.get('user') ?? '').trim().toLowerCase() !== 'mia' || form.get('password') !== 'yoga1234') return send(200, signIn('Wrong user name or password.'));
    const id = randomUUID(); sessions.add(id);
    return go('/classes', { 'set-cookie': `sid=${id}; Path=/; HttpOnly; SameSite=Lax` });
  }
  if (url.pathname === '/sign-out') { sessions.delete(sid); return go('/'); }
  if (url.pathname.startsWith('/api/')) {
    if (!signedIn) return json(401, { error: 'Signed out' });
    const data = JSON.parse(body), b = bookings.find((x) => x.id === data.id && !x.cancelled);
    if (url.pathname === '/api/book') {
      const c = classes.find((k) => k.id === data.classId), name = String(data.name).trim().replace(/\s+/g, ' ');
      if (!c || !name || (!bug('below') && !(Number.isInteger(data.seats) && data.seats > 0))) return json(400, { error: 'Please check the booking.' });
      if (tooLong(name, String(data.note).trim())) return json(400, { error: tooLong(name, String(data.note).trim()) });
      if (!bug('last') && data.seats > left(c)) return json(409, { error: left(c) < 1 ? 'Sorry, this class is full now.' : `Sorry, there ${left(c) === 1 ? 'is' : 'are'} only ${seats(left(c))} left now.` });
      if (bug('twice')) await new Promise((ok) => setTimeout(ok, 400)); // time enough for a second click
      bookings.push({ id: ++lastId, classId: c.id, seats: data.seats, name: bug('apostrophe') ? name.split("'")[0] : name, note: String(data.note).trim() });
      return json(200, { id: lastId });
    }
    if (!b) return json(404, { error: 'This booking no longer exists.' });
    if (url.pathname === '/api/note') { if (tooLong('', String(data.note).trim())) return json(400, { error: tooLong('', String(data.note).trim()) }); if (!bug('note')) b.note = String(data.note).trim(); return json(200, {}); }
    if (url.pathname === '/api/cancel') { b.cancelled = true; return json(200, {}); }
  }
  if (!signedIn) return url.pathname === '/' ? send(200, signIn()) : go('/');
  if (url.pathname === '/') return go('/classes');
  if (url.pathname === '/classes') return send(200, classesPage());
  if (url.pathname === '/bookings') return send(200, bookingsPage(url.searchParams.has('booked')));
  if (url.pathname.startsWith('/calendar/')) {
    const b = bookings.find((x) => url.pathname === `/calendar/${x.id}.ics`), c = classes.find((k) => k.id === b?.classId);
    if (!c) return send(404, page('Not found', '<p>This booking does not exist.</p>'));
    const [day, time] = c.when.split(' '), date = `202702${{ Monday: '01', Tuesday: '02', Friday: '05' }[day]}T${time.replace(':', '')}00`;
    return send(200, ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Studio//EN', 'BEGIN:VEVENT', `UID:${b.id}@studio.example`, `DTSTAMP:${date}Z`, `DTSTART:${date}`, 'DURATION:PT1H', `SUMMARY:${c.name}`, 'RRULE:FREQ=WEEKLY', 'END:VEVENT', 'END:VCALENDAR', ''].join('\r\n'), 'text/calendar');
  }
  return send(404, page('Not found', '<p>This page does not exist. <a href="/classes">See the classes</a></p>'));
});
server.listen(Number(process.argv[2] ?? 0), '127.0.0.1', () => console.log(`http://127.0.0.1:${server.address().port}/`));
