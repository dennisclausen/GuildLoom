import fs from 'node:fs';
const toc=fs.readFileSync('GuildLoom/GuildLoom.toc','utf8');
const core=fs.readFileSync('GuildLoom/Core.lua','utf8');
const version=/^## Version:\s*(\S+)/m.exec(toc)?.[1];
const coreVersion=/ns\.VERSION\s*=\s*"([^"]+)"/.exec(core)?.[1];
const pkg=JSON.parse(fs.readFileSync('package.json','utf8'));
const lock=JSON.parse(fs.readFileSync('package-lock.json','utf8'));
if(!/^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$/.test(version||'') || version!==coreVersion || version!==pkg.version) throw Error('TOC, Core and package.json versions must agree (SemVer).');
if(lock.version!==version || lock.packages[''].version!==version) throw Error('Lockfile version mismatch');
const latest=/^## (\S+) – \d{4}-\d{2}-\d{2}\s*$/m.exec(fs.readFileSync('CHANGELOG.md','utf8'))?.[1];
if(latest!==version) throw Error('Missing or outdated version at top of changelog');
if(!/^## Interface: 16001\s*$/m.test(toc) || !/^## X-Target-Build: 71619\s*$/m.test(toc)
    || !/ns\.TARGET_BUILD\s*=\s*71619\b/.test(core)) throw Error('Forever target mismatch');
if(toc.split(/\r?\n/).some(line=>line.trim()==='Bindings.xml')) throw Error('Bindings.xml uses the dedicated WoW bindings loader, not the TOC XML loader');
const bindings=fs.readFileSync('GuildLoom/Bindings.xml','utf8');
const modules=toc.split(/\r?\n/).map(x=>x.trim()).filter(x=>x.endsWith('.lua'));
const files=fs.readdirSync('GuildLoom').filter(name=>name.endsWith('.lua'));
if(files.length!==modules.length || files.some(name=>!modules.includes(name))) throw Error('TOC must load every module exactly once');
const fixture=fs.readFileSync('tests/access.lua','utf8');
const groups=[...fixture.matchAll(/for _,module in ipairs\(\{("[\w",]+)\}\) do/g)];
const order=groups.flatMap(m=>JSON.parse('['+m[1]+']')).concat('Bootstrap');
if(order.map(s=>s+'.lua').join('|')!==modules.join('|')) throw Error('Complete login fixture must follow the actual TOC order');
if(!/^## SavedVariables:.*\bGuildLoomAccess\b/m.test(toc) || !fs.existsSync('GuildLoom/KeyGenerator.html')) throw Error('Account storage or offline key generator missing');
const cue=fs.readFileSync('GuildLoom/Media/Achtung.ogg');
const icon=fs.readFileSync('GuildLoom/Media/GuildLoom.tga');
for (const [file,w,h] of [['Chess',512,128],['Icons',256,256],['Horizon',512,128]]) {
  const image=fs.readFileSync('GuildLoom/Media/'+file+'.tga');
  if(image.length!==18+w*h*4 || image[2]!==2 || image.readUInt16LE(12)!==w ||
      image.readUInt16LE(14)!==h || image[16]!==32 || image[17]!==8) throw Error('Invalid Modern texture '+file);
}
for(const name of ['Outfit.ttf','Outfit-SemiBold.ttf']) {
  if(fs.readFileSync('GuildLoom/Media/'+name).readUInt32BE(0)!==65536) throw Error('Invalid TrueType font '+name);
}
for(const name of ['LICENSE-Lucide.txt','OFL-Outfit.txt']) {
  if(!fs.readFileSync('GuildLoom/Media/'+name,'utf8').includes('Copyright')) throw Error('Missing credit in '+name);
}
if(!toc.split(/\r?\n/).includes('## IconTexture: Interface\\AddOns\\GuildLoom\\Media\\GuildLoom.tga')
    || icon.length!==18+128*128*4 || icon[2]!==2 || icon.readUInt16LE(12)!==128
    || icon.readUInt16LE(14)!==128 || icon[16]!==32 || icon[17]!==8)
  throw Error('Expected the addon list icon as an uncompressed 128 x 128 BGRA texture.');
if(cue.length<64 || cue.toString('ascii',0,4)!=='OggS' || cue.toString('ascii',29,35)!=='vorbis') throw Error('Invalid officer login sound');
if(!bindings.includes('name="GUILDLOOM_TOGGLE"') || !bindings.includes('GuildLoom_ToggleMain();')) throw Error('Main window keybinding missing');
if(process.env.GITHUB_REF?.startsWith('refs/tags/') && process.env.GITHUB_REF!==`refs/tags/v${version}`) throw Error('Tag and addon version disagree');
console.log(`Version ${version}: Core, TOC, package, changelog and keybinding loader agree.`);

// WoW's Group metadata must match the parent's case-sensitive directory name.
// Verify the load boundary, including every companion used by the login tests.
const children = {
  BiS: ['bis','BiS'], Crafting: ['craft','Directory','Plugin'],
  Games: ['games','Chess','ChessMatch','ChessStandings','ChessUI','ChessStandingsUI','Plugin'],
  Loot: ['loot','LootCouncil'], Management: ['management','Plugin'],
  Rolls: ['rolls','Rolls','Native','Sync','Insights','RollWindows','RollHUD','RollUI','Plugin'],
  Polls: ['polls','Plugin'], PvP: ['pvp','Plugin'],
  Reports: ['reports','Reports','NetworkReports','InboxUI','ReportUI','Plugin'],
};
const catalog = fs.readFileSync('GuildLoom/Bundled.lua','utf8');
const folders = fs.readdirSync('.').filter(dir => /^GuildLoom_/.test(dir));
if(folders.length!==Object.keys(children).length) throw Error('Unexpected suite folder count');
for (const [suffix,[id,...names]] of Object.entries(children)) {
  const dir='GuildLoom_'+suffix;
  const manifest=fs.readFileSync(dir+'/'+dir+'.toc','utf8').trim().split(/\r?\n/);
  const fields=['## Interface: 16001','## X-Target-Build: 71619','## Version: '+version,
    '## Dependencies: GuildLoom','## X-GuildLoom-Plugin: '+id];
  if (id==='reports') fields.push('## SavedVariables: GuildLoomReports');
  for (const key of ['Group','Category','Category-deDE','IconTexture']) {
    const field=toc.split(/\r?\n/).find(s=>s.startsWith('## '+key+': '));
    if(!field || (key==='Group' && field!=='## Group: GuildLoom')) throw Error('Invalid parent '+key);
    fields.push(field);
  }
  for(const field of fields) if(!manifest.includes(field)) throw Error(dir+' requires '+field);
  if (!catalog.includes('declare("'+id+'","'+dir+'",')) throw Error('Missing plugin registration for '+dir);
  const expected=names.map(name=>name+'.lua');
  const actual=manifest.filter(s=>s && !s.startsWith('#'));
  if(actual.join('|')!==expected.join('|') ||
      fs.readdirSync(dir).filter(n=>n.endsWith('.lua')).sort().join('|')!==expected.sort().join('|'))
    throw Error('Invalid child script list in '+dir);
  if (names[0]!=='Plugin' && !fixture.includes(id+'={'+names.map(x=>JSON.stringify(x)).join(',')+'}'))
    throw Error('Child fixture order differs from '+dir);
}
console.log(`Native AddOns: ${folders.length} bundled plugins grouped under GuildLoom.`);
