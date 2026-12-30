// Original 32 px pixel art, authored in top-left UI coordinates.
// Run `node scripts/emoji-atlas.mjs` to rebuild or add --check for CI.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';

const folder = new URL('../GuildLoom/Media/', import.meta.url);
const file = new URL('Emoji.tga', folder);
const SIZE = 32, WIDTH = 256, HEIGHT = 128;
const atlas = Buffer.alloc(18 + WIDTH * HEIGHT * 4);
atlas[2] = 2; // Uncompressed true color, bottom-left origin.
atlas.writeUInt16LE(WIDTH, 12);
atlas.writeUInt16LE(HEIGHT, 14);
atlas[16] = 32;
atlas[17] = 8; // Eight bits of alpha.

const ink = 0x251427, brown = 0x461e23, white = 0xfffdf0, glint = 0xffffb0;
const gold = [0xfff677, 0xffdf39, 0xffc127, 0xff9722, 0xf46d20, 0xb93b26];
const scarlet = [0xff9a87, 0xff5264, 0xff233a, 0xdc154a, 0x9c123b];
const blue = [0xc2ffff, 0x65efff, 0x29b8ff, 0x2669e4, 0x363582];
const ivory = [0xffffff, 0xfffced, 0xf5ebd7, 0xc6bed3, 0x907aa6];
const hand = [0xfff68a, 0xffd948, 0xffb52b, 0xf78321, 0xc5421b];
const crease = 0x8c3620;
let pixels;
const names = [];

// Solid masks keep the alpha channel clean at the edge of each sprite.
const oval = (cx, cy, rx, ry = rx) => (x,y) => ((x-cx)/rx)**2 + ((y-cy)/ry)**2 <= 1;
const rect = (l,t,r,b) => (x,y) => x >= l && x < r && y >= t && y < b;
const union = (...shapes) => (x,y) => shapes.some(shape => shape(x,y));
const cut = (shape,hole) => (x,y) => shape(x,y) && !hole(x,y);
const poly = (...p) => (x,y) => {
  let inside = false;
  for (let i=0, j=p.length-2; i<p.length; j=i, i+=2) {
    if ((p[i+1]>y) !== (p[j+1]>y) &&
        x < p[i]+(y-p[i+1])*(p[j]-p[i])/(p[j+1]-p[i+1])) inside = !inside;
  }
  return inside;
};
const path = (width,...p) => (x,y) => {
  for (let i=0; i<p.length-2; i+=2) {
    const dx=p[i+2]-p[i], dy=p[i+3]-p[i+1];
    const t=Math.max(0, Math.min(1, ((x-p[i])*dx+(y-p[i+1])*dy)/(dx*dx+dy*dy)));
    if ((x-p[i]-t*dx)**2 + (y-p[i+1]-t*dy)**2 <= width*width/4) return true;
  }
  return false;
};
const band = (colors,amount) => colors[Math.max(0, Math.min(colors.length-1, Math.floor(amount*colors.length)))];
const shade = (colors,y0=3,y1=29,tilt=.12) => (x,y) => band(colors,(y-y0+tilt*(x-16))/(y1-y0));
function paint(mask, color, outline=0, edge=ink) {
  const offset = Math.floor(outline);
  if (outline) for (let y=1; y<SIZE-1; ++y) {
    for (let x=1; x<SIZE-1; ++x) {
      if (!mask(x+.5,y+.5)) continue;
      for (let j=-offset; j<=offset; j++) for (let i=-offset; i<=offset; i++) {
        if (i*i+j*j > outline*outline || x+i<1 || x+i>30 || y+j<1 || y+j>30) continue;
        pixels[(y+j)*SIZE+x+i]=edge;
      }
    }
  }
  for (let y=1; y<SIZE-1; ++y) for (let x=1; x<SIZE-1; ++x) {
    if (mask(x+.5,y+.5)) pixels[y*SIZE+x]=typeof color==='function' ? color(x+.5,y+.5) : color;
  }
}
function line(color,width,...coords) { paint(path(width,...coords),color); }
function sprite(name,draw) {
  const index = names.length;
  pixels = new Array(SIZE*SIZE);
  draw();
  const x0 = (index%8)*SIZE, y0 = Math.floor(index/8)*SIZE;
  pixels.forEach((value,i) => {
    const x = x0+i%SIZE, y = y0+Math.floor(i/SIZE);
    const offset = 18+4*((HEIGHT-1-y)*WIDTH+x);
    // BGRA on disk.
    atlas.writeUInt32LE(0xff000000+value,offset);
  });
  names.push(name);
}

// Faces. The lighting stays on the upper left even on the upside-down smile.
function face(colors=gold, radius=13, x0=16,y0=16) {
  paint(oval(x0,y0,radius), (x,y) => {
    const dx=(x-x0)/radius, dy=(y-y0)/radius;
    const edge=dx*dx+dy*dy;
    const luminance=.23+.37*dy+.14*dx+.39*edge + (edge>.85 ? .14 : 0);
    return band(colors,luminance);
  },2);
  if (colors===gold) line(glint,2,x0-8,y0-7,x0-6,y0-9,x0-4,y0-10);
}
function eye(x,y=13) {
  paint(oval(x,y,2.55,3.8),ink);
  paint(rect(x-1,y-2,x+1,y),white);
}
function pair() { eye(10.5); eye(21.5); }
function happyEyes(y=14) {
  for (const x of [10.5,21.5]) line(ink,3.2,x-3,y,x-1,y-2.6,x+1,y-2.6,x+3,y);
}
function smile() {
  line(brown,3.3,8.5,18.5,11,21.5,14,23,18,23,21,21.5,23.5,18.5);
}
function mouth(teeth=true) {
  paint(poly(6,17,26,17,25,21,22,25,18,27,14,27,10,25,7,21),ink);
  if (teeth) paint(poly(8,18,24,18,23,21,9,21),white);
  paint(poly(11,24,14,23,18,23,21,24,18,26,14,26),0xff5871);
}
function tear(x,y,r=1) {
  const drop=union(oval(x,y+1*r,3.35*r,3.6*r),poly(x-3*r,y,x,y-6*r,x+3*r,y));
  paint(drop,shade(blue,y-5*r,y+6*r,0),1.45,0x293461);
  paint(oval(x-r,y,r,1.3*r),white);
}
function heartShape(x,y,r) {
  return union(oval(x-r*.44,y-r*.31,r*.56,r*.56),oval(x+r*.44,y-r*.31,r*.56,r*.56),
    poly(x-r*.91,y-r*.04,x,y+r,x+r*.91,y-r*.04,x,y-r*.43));
}
sprite('smile', () => { face(); pair(); smile(); });
sprite('grin', () => { face(); happyEyes(13.5); mouth(); });
sprite('joy', () => {
  face(gold,12.5); happyEyes(); mouth();
  tear(5,19,.93); tear(27,19,.93);
});
sprite('wink', () => {
  face(); eye(10,13);
  line(ink,3,18.5,14,21,11.5,23,11.5,25,13);
  line(brown,3.2,9.5,20,13,22.5,17,23,21,21,24,17.5);
});
sprite('tongue', () => {
  face(); pair();
  line(brown,3.3,7.5,18.5,11,21,21,21,24.5,18.5);
  paint(union(rect(11,21,21,25),oval(16,25,5,4)),shade(scarlet,18,34),1.5,brown);
  line(0xae1c49,1.55,16,21,16,25); line(0xffacca,1.5,13,23,13,25);
});
sprite('heart_eyes', () => {
  face();
  for (const x of [9.5,22.5]) {
    paint(heartShape(x,12,5.55),shade(scarlet,4,19,0),1.45,0x7d113c);
    paint(oval(x-2,10,1.3,1),white);
  }
  paint(poly(9,19,23,19,21,23,18,25,14,25,11,23),brown);
  paint(oval(16,23,3,1.2),0xff5476);
});
sprite('sunglasses', () => {
  face();
  line(ink,3,3,11,29,11);
  for (const x of [9.5,22.5]) {
    paint(poly(x-5.8,10,x+5.8,10,x+5,16,x+3,18,x-3,18,x-5,16),ink);
    paint(poly(x-4.8,10,x+4.8,10,x+3.8,15,x-3.8,15),shade([0x293f6b,0x302049],10,15,0));
    line(0x3569ae,2.5,x-3,15,x,11); line(0x81d8ff,1.5,x-3,13,x-1,11);
  }
  line(brown,3,11.5,22.5,16,23.5,20,22.5,22,20.5);
});
sprite('thinking', () => {
  face();
  line(brown,2.2,7,9,9,7,13,7); line(brown,2.3,18,9,24,11);
  paint(oval(11,12.5,2.2,2.6),ink); paint(oval(22,15.5,2.3,2.6),ink);
  line(brown,2.5,11,20,15,19,20,20);
  paint(union(path(4.5,11,24,21,23),oval(17,26,6,3),path(4.2,21,26,25,20)),shade(hand,19,30),1.6,brown);
  line(glint,1.7,11,23.5,18,22.5); line(crease,1.5,13,26,18,26);
});
sprite('cry', () => {
  face(); eye(10,14); eye(22,14);
  line(brown,2,6,10,12,7); line(brown,2,20,7,26,10);
  line(brown,3,11,24,14,21,18,21,21,24);
  tear(7,20,.96);
});
sprite('sob', () => {
  face();
  for (const x of [9,23]) {
    paint(union(rect(x-3,13,x+3,25),oval(x,25,3,2.5)),shade(blue,10,30,0),1,0x2053ae);
    line(0xd0ffff,1.8,x-1,14,x-1,23);
  }
  line(ink,3.2,5,13,12,11); line(ink,3.2,20,11,27,13);
  paint(oval(16,22,4,5),ink); paint(oval(16,24,2.25,1.5),0xff7190);
});
sprite('angry', () => {
  face([0xff522d,0xfe381c,0xff6824,0xff9128,0xff9f28,0xca3727]);
  paint(oval(10.5,15,2.7,3),ink); paint(oval(21.5,15,2.7,3),ink);
  line(ink,3.5,6,10,13.5,14.5); line(ink,3.5,18.5,14.5,26,10);
  line(brown,3,10,24,14,21,18,21,22,24);
});
sprite('surprised', () => {
  face();
  for(const x of [10,22]) {
    paint(oval(x,12.5,4.2,5),white,1.1,brown);
    paint(oval(x,13,2.3,3),ink);
  }
  paint(oval(16,22,4.3,5),ink); paint(oval(16,25,2.2,1.25),0xff6b82);
});
sprite('sweat_smile', () => {
  face(); happyEyes(14); mouth(); tear(26,9,1.18);
});
sprite('rofl', () => {
  face(gold,12);
  line(ink,2.75,6,18,11,18,10,13);
  line(ink,2.75,13,10,18,11,18,6);
  paint(poly(10,24,24,10,27,14,27,19,24,24,19,27,14,27),ink);
  paint(poly(12,24,24,12,25,15,15,25),white);
  paint(poly(21,25,22,22,25,20,25,23,23,25),0xff5774);
  tear(6,24,.92); tear(26,7,.93);
});
sprite('upside_down', () => {
  face(); eye(10.5,20); eye(21.5,20);
  line(brown,3.3,8,13,11,10,14,9,18,9,21,10,24,13);
});
sprite('skull', () => {
  const head=union(oval(16,14,12.7,11.3),rect(11,19,21,29),rect(8,14,24,27));
  paint(head,shade(ivory,3,29),2);
  paint(oval(10,15,4.6,4.8),ink); paint(oval(22,15,4.6,4.8),ink);
  paint(poly(14,22,16,18,18,22),ink);
  line(ink,2,13,25,13,29); line(ink,2,19,25,19,29);
  line(0xc1adc2,1.6,17,4,14,7,17,8,15,10);
});

// Emblems and gestures.
function gem(broken) {
  const shape=heartShape(16,16,13);
  const split=path(3,18,4,14,13,19,16,14,21,16,29);
  paint(broken ? cut(shape,split) : shape,(x,y) => {
    const d=Math.min((x-10)**2,(x-22)**2)+(y-11)**2;
    return band(scarlet,.14+.018*y+.002*d);
  },2);
  line(0xff9395,2.4,6,12,8,9,10,8);
  line(0xffdbcd,2,7,10,9,8);
  line(0xff8b80,2,21,8,23,8,25,10);
  if (broken) line(ink,3.2,17,7,14,13,19,16,14,21,16,28);
}
sprite('heart',()=>gem(false));
sprite('broken_heart',()=>gem(true));
function thumb(down) {
  const flip=shape => (x,y)=>shape(x,down?32-y:y);
  const s=(color,width,...coords)=>paint(flip(path(width,...coords)),color);
  const silhouette=union(poly(7,15,12,12,16,7,18,4,21,5,20,13,26,13,27,17,25,25,22,27,14,27,7,24),
    path(5,17,11,19,5.5), ...[15,18.5,22,25].map((y,i)=>path(4.5,19,y,27-i,y)));
  paint(flip(silhouette),shade(hand,4,31),2);
  for(const [x,y] of [[27,17],[26,20.5],[25,24]]) s(crease,1.8,x,y,x-5,y);
  s(crease,1.5,19,13,15,16,16,20);
  s(glint,2,11,16,16,11,18,6);
  paint(flip(rect(3,13,9,27)),shade(blue,11,29,0),1.6);
  paint(flip(oval(6,23.5,1.1)),white);
}
sprite('thumbs_up',()=>thumb(false));
sprite('thumbs_down',()=>thumb(true));
sprite('clap',()=>{
  paint(union(poly(5,21,6,12,15,8,23,18,16,26),path(4,7,16,13,7),path(4,13,14,17,7)),shade(hand,0,20),1.6);
  const palm=union(poly(7,24,11,14,21,12,26,14,23,22,17,28,12,28),
    path(4.5,11,22,10,13),path(4,14,18,21,8),path(4,18,18,25,11),path(4,20,21,27,15),
    path(4,20,25,27,19));
  paint(palm,shade(hand,9,31),2);
  line(crease,1.4,12,17,15,20,14,24);
  line(crease,1.6,22,10,17,16); line(crease,1.6,26,13,20,19); line(crease,1.6,27,17,23,21);
  line(glint,2,10,14,11,18); line(glint,2,19,11,21,8);
  for(const coords of [[5,5,8,8],[12,2,12,5],[2,11,5,12]]) paint(path(2.4,...coords),0xffed68,1);
});
sprite('pray',()=>{
  for(const side of [1,-1]){
    const reflect=fn => (x,y)=>fn(side===1?x:32-x,y);
    paint(reflect(union(poly(4,23,8,16,12,5,15,4,15,21,10,28),path(4,13,12,13,5))),shade(hand,4,29,0),1.65);
    paint(reflect(path(1.7,9,19,12,16,12,12)),crease);
    paint(reflect(path(1.5,13,5,11,10)),glint);
    paint(reflect(poly(3,22,6,20,12,27,11,29,3,29)),shade(blue,19,31),1.6);
  }
  line(ink,2.5,16,5,16,21);
});
sprite('muscle',()=>{
  const arm=union(poly(4,22,7,10,10,5,16,4,18,9,14,13,13,19,19,18,25,19,29,18,29,26,15,28,6,27),
    oval(9,23,6,5),oval(20,21,7,7),oval(13,8,6,5));
  paint(arm,shade(hand,3,30),2);
  line(crease,2,14,13,10,12); line(crease,2,16,5,16,8,13,9);
  line(crease,2,10,23,14,21,16,17); line(crease,2,25,17,27,21);
  line(glint,2,16,19,19,17,22,17); line(glint,2,7,19,9,14); line(glint,2,11,6,14,5);
});
sprite('wave',()=>{
  const palm=union(oval(17,21,9,7.8),poly(8,20,9,12,19,8,24,11,26,21,18,23),
    path(4,10,17,6,10),path(4,14,14,10,6),path(4,18,13,15,4),
    path(4,22,13,20.5,6),path(5,23,20,27,13));
  paint(palm,shade(hand,5,29),1.65);
  line(crease,1.6,10,10,13,15); line(crease,1.6,14,6,17,13); line(crease,1.6,19,6,21,12);
  line(crease,1.75,24,17,20,19,18,23);
  line(glint,2,11,17,12,21);
  for(const coords of [[24,3,27,5,29,9],[3,22,5,26,8,29]]) paint(path(2.3,...coords),0x6eedff,1);
});

// Reactions and party icons.
sprite('fire',()=>{
  paint(union(poly(4,20,5,11,10,15,13,9,13,2.5,20,7,23,14,27,11,28,20),oval(16,19,12,10)),
    shade([0xffdb45,0xff9831,0xfa5523,0xe72d26,0xbc163c],2,28),2);
  paint(union(poly(8,20,14,16,17,10,21,20,24,17,24,23,9,25),oval(16,22,8,6)),0xffaa16);
  paint(union(poly(11,24,16,16,19,23,21,21,21,25),oval(16,24,5,4)),0xffed33);
  paint(poly(14,26,16,21,19,26,17,28,15,28),white);
});
sprite('star',()=>{
  const shape=poly(16,2,21,11,30,12,23,19,25,29,16,24,7,29,9,19,2,12,11,11);
  paint(shape,shade(gold,4,30),1.8);
  paint(poly(16,3,16,17,12,12),glint);
  paint(poly(16,17,29,12,23,19),0xffb60c);
  paint(poly(16,17,23,19,25,28),0xffe643);
  paint(poly(16,17,8,28,16,24),0xff9a0d);
  paint(poly(16,17,3,12,12,12),white);
  paint(oval(15.5,15.5,2.5),glint);
});
function twinkle(x,y,rx,ry,palette) {
  paint(poly(x,y-ry,x+rx*.36,y-ry*.25,x+rx,y,x+rx*.36,y+ry*.25,
    x,y+ry,x-rx*.36,y+ry*.25,x-rx,y,x-rx*.36,y-ry*.25),shade(palette,y-ry,y+ry,0),1.5);
  paint(oval(x,y,rx*.26,ry*.4),white);
}
sprite('sparkles',()=>{
  twinkle(12,17,10,13,gold); twinkle(24,7,6,6,blue); twinkle(25,24,5,6,gold);
});
sprite('tada',()=>{
  const cone=poly(3,29,10,8,24,22);
  paint(cone,shade([0xffec6a,0xffb322,0xf38922],11,28),2);
  for(const [x,y] of [[6,17],[10,10]]) {
    const stripe=path(4,x,y,x+11,y+11);
    paint((a,b)=>cone(a,b)&&stripe(a,b),shade([0xff5d8a,0xd22974,0x972360],10,27));
  }
  paint(path(3.2,11,10,22,21),0x653064,1.55);
  line(white,1.65,7,21,10,13);
  paint(path(2.7,16,13,20,8,18,5,23,3),0xffec56,1);
  paint(path(2.8,20,16,25,12,29,15),0x55e6f9,1);
  paint(rect(25,5,29,9),0xfe5885,1);
  paint(rect(7,3,11,6),0x5caeff,1);
  paint(rect(25,23,29,27),0xa4ed33,1);
});
function mug(cx,cy,k,dir,angle) {
  const draw=(shape,color,outline=0)=>{
    const map=(x,y)=>[16+dir*((x-cx)*Math.cos(angle)-(y-cy)*Math.sin(angle))/k,
      16+((x-cx)*Math.sin(angle)+(y-cy)*Math.cos(angle))/k];
    const fn=(x,y)=>shape(...map(x,y));
    paint(fn,typeof color==='function'?(x,y)=>color(...map(x,y)):color,outline);
  };
  draw(cut(oval(23,17,7,8),oval(23,17,3,4)),shade(ivory,10,27),1.65);
  draw(rect(5,8,23,29),shade(ivory,10,31),1.7);
  draw(rect(7,10,21,26),shade([0xffb620,0xffcd2c,0xffab0d,0xf3780c,0xbd4720],11,27,0));
  draw(rect(10,14,12,24),0xffec70);
  draw(rect(17,13,19,24),0xc86a09);
  draw(rect(6,26,22,28),white);
  draw(union(oval(8,8,4,4),oval(13,6,5,4),oval(19,7,5,4),rect(5,7,23,11),oval(9,11,2,4)),shade(ivory,4,16),1.25);
}
sprite('beer',()=>mug(16,16,1,1,0));
sprite('cheers',()=>{
  mug(9,18,.66,-1,-.17);
  mug(23,18,.66,1,.17);
  for (const coords of [[16,2,16,5],[9,4,11,6],[23,4,21,6]]) paint(path(2,...coords),0xffef63,1);
});
sprite('eyes',()=>{
  for(const x of [9,23]) {
    paint(oval(x,16,6.1,10.8),shade(ivory,9,27),1.75);
    paint(oval(x-2,17,3.8,6.7),ink);
    paint(oval(x-2.5,14,1.6,2),white);
  }
});
sprite('check',()=>{
  const mark=poly(2,17,7,12,13,18,25,4,30,9,13,28);
  paint(mark,shade([0xc3ff50,0x76fa38,0x21e451,0x0cbc49,0x06874b],6,28),1.8);
  line(0xcfff99,2,6,15,12,21); line(0xe1ffbe,2,15,19,25,7);
});

if (names.length!==32 || new Set(names).size!==names.length) throw Error('Expected 32 distinct emoji');
if (process.argv.includes('--check')) {
  const lua=readFileSync(new URL('../GuildLoom/Emoji.lua',import.meta.url),'utf8');
  const codes=Array.from(lua.matchAll(/^add\("([^"]+)"/gm),m=>m[1]);
  if (codes.join(',')!==names.join(',')) throw Error('Emoji.lua and sprite order differ');
  if (!readFileSync(file).equals(atlas)) throw Error('Rebuild GuildLoom/Media/Emoji.tga with node scripts/emoji-atlas.mjs');
  console.log('Emoji atlas matches all 32 sprites.');
} else {
  mkdirSync(folder,{recursive:true});
  writeFileSync(file,atlas);
  console.log('Wrote GuildLoom/Media/Emoji.tga');
}
