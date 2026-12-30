import fs from 'node:fs';
const toc=fs.readFileSync('GuildLoom/GuildLoom.toc','utf8');
const core=fs.readFileSync('GuildLoom/Core.lua','utf8');
const version=/^## Version:\s*(\S+)/m.exec(toc)?.[1];
const coreVersion=/ns\.VERSION\s*=\s*"([^"]+)"/.exec(core)?.[1];
const pkg=JSON.parse(fs.readFileSync('package.json','utf8'));
if(!/^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$/.test(version||'') || version!==coreVersion || version!==pkg.version) throw Error('TOC, Core and package.json versions must agree (SemVer).');
if(!fs.readFileSync('CHANGELOG.md','utf8').includes(`## ${version}`)) throw Error('Missing version in changelog');
if(toc.split(/\r?\n/).some(line=>line.trim()==='Bindings.xml')) throw Error('Bindings.xml uses the dedicated WoW bindings loader, not the TOC XML loader');
const bindings=fs.readFileSync('GuildLoom/Bindings.xml','utf8');
const modules=toc.split(/\r?\n/).map(x=>x.trim()).filter(x=>x.endsWith('.lua'));
let previous=-1;
for(const name of ['Locale','Core','OfficerAlerts','Crypto','Access','ChatGuard','Emoji','Transport','Services','UI','EmojiUI','AccessUI','Welcome','Bootstrap']){
  const index=modules.indexOf(name+'.lua');
  if(index<=previous || !fs.existsSync('GuildLoom/'+name+'.lua')) throw Error('Missing or misplaced access dependency '+name);
  previous=index;
}
if(!/^## SavedVariables:.*\bGuildLoomAccess\b/m.test(toc) || !fs.existsSync('GuildLoom/KeyGenerator.html')) throw Error('Account storage or offline key generator missing');
const cue=fs.readFileSync('GuildLoom/Media/Achtung.ogg');
if(cue.length<64 || cue.toString('ascii',0,4)!=='OggS' || cue.toString('ascii',29,35)!=='vorbis') throw Error('Invalid officer login sound');
if(!bindings.includes('name="GUILDLOOM_TOGGLE"') || !bindings.includes('GuildLoom_ToggleMain();')) throw Error('Main window keybinding missing');
if(process.env.GITHUB_REF?.startsWith('refs/tags/') && process.env.GITHUB_REF!==`refs/tags/v${version}`) throw Error('Tag and addon version disagree');
console.log(`Version ${version}: Core, TOC, package, changelog and keybinding loader agree.`);
