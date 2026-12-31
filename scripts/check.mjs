import fs from 'node:fs';
import path from 'node:path';
import luaparse from 'luaparse';
import './verify-release.mjs';
const folders = [...fs.readdirSync('.').filter(dir => /^GuildLoom(?:_\w+)?$/.test(dir)), 'tests'];
let count = 0;
for (const folder of folders) {
  if (!fs.existsSync(folder)) continue;
  for (const entry of fs.readdirSync(folder)) {
    if (!entry.endsWith('.lua')) continue;
    const file = path.join(folder, entry);
    luaparse.parse(fs.readFileSync(file, 'utf8'), {luaVersion:'5.1'});
    count++;
  }
}
const toc = fs.readFileSync('GuildLoom/GuildLoom.toc', 'utf8');
for (const line of toc.split(/\r?\n/).filter(s=>s && !s.startsWith('#'))) {
  if (!fs.existsSync(path.join('GuildLoom',line))) throw Error(`Missing TOC file: ${line}`);
}
if (!toc.includes('## Interface: 16001') || !toc.includes('## X-Target-Build: 71619')) throw Error('Wrong client target');
console.log(`Lua 5.1 syntax OK: ${count} files; TOC and build target OK.`);
