import fs from 'node:fs';
const t = fs.readFileSync('README.md', 'utf8');
process.exit(t.includes('receive an email') && !t.includes('recieve') ? 0 : 1);
