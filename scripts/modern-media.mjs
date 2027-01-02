// Optional maintainer tool. Run from the repository root with @napi-rs/canvas
// and lucide-static@0.468.0. No asset compilation happens in the game client.
import { createRequire } from "node:module";
import { readFileSync, writeFileSync, copyFileSync } from "node:fs";
const require=createRequire(import.meta.url);
const { createCanvas, Path2D, loadImage } = require("@napi-rs/canvas");
function save(canvas, name) {
  const { width: w, height: h } = canvas;
  const rgba = canvas.getContext("2d").getImageData(0,0,w,h).data;
  const out = Buffer.alloc(18+4*w*h);
  out[2]=2; out.writeUInt16LE(w,12); out.writeUInt16LE(h,14); out[16]=32; out[17]=8;
  for (let i=0;i<w*h;i++) {
    const j=4*((h-1-Math.floor(i/w))*w+i%w);
    out.set([rgba[j+2],rgba[j+1],rgba[j],rgba[j+3]],18+i*4);
  }
  writeFileSync("GuildLoom/Media/"+name+".tga",out);
}
const names=[
  "users","panels-top-left","settings","shield-check","message-circle","log-in","circle-plus","user-plus",
  "refresh-cw","log-out","circle-help","crown","messages-square","clipboard-check","book-open","map",
  "gamepad-2","megaphone","calendar-days","hammer","users-round","arrow-left-right","chart-column","lock",
  "user","swords","activity","search","refresh-cw","star","link","x",
  null,null,"chevron-up","chevron-down","check","chevron-right",null,"dices",
  "coins","wand-sparkles","lock-open","history","gem",null,null
];
const atlas=createCanvas(256,256);
const brush=atlas.getContext("2d");
for(const [i,name] of names.entries()){
  const x=i%8*32,y=Math.floor(i/8)*32;
  if(name){
    const svg=readFileSync(require.resolve("lucide-static/icons/"+name+".svg"),"utf8")
        .replace("currentColor","#fff").replace('stroke-width="2"','stroke-width="1.8"')
        .replace('width="24"','width="32"').replace('height="24"','height="32"');
    brush.drawImage(await loadImage(Buffer.from(svg)),x,y,32,32);
  }else if(i===45||i===46){
    // Both fades are tinted in the HUD. Leave a transparent gutter at the edges.
    const fade=i===45 ? brush.createRadialGradient(x+16,y+16,0,x+16,y+16,15)
                      : brush.createLinearGradient(x+1,y,x+31,y);
    fade.addColorStop(0,"#ffffffff");fade.addColorStop(.5,i===45?"#ffffff42":"#ffffff73");
    fade.addColorStop(1,"#ffffff00");
    brush.fillStyle=fade;brush.fillRect(x+1,y+1,30,30);
  }else{
    brush.beginPath();brush.fillStyle="#fff";
    if(i===32)brush.roundRect(x+1,y+7,30,18,9);
    else brush.arc(x+16,y+16,i===33?14:10,0,Math.PI*2);
    brush.fill();
  }
}
save(atlas,"Icons");
copyFileSync(require.resolve("lucide-static/LICENSE"),"GuildLoom/Media/LICENSE-Lucide.txt");

// Dusk over a mountain pass. Leave room for titles with a soft left edge.
const horizon=createCanvas(512,128), c=horizon.getContext("2d");
let seed=71619;
const random=()=>((seed=seed*16807%2147483647)/2147483647);
const fill=(s,color)=>{c.fillStyle=color;c.fill(new Path2D(s))};
function glow(x,y,r,center,edge){
  const g=c.createRadialGradient(x,y,0,x,y,r);g.addColorStop(0,center);g.addColorStop(1,edge);
  c.fillStyle=g;c.fillRect(x-r,y-r,2*r,2*r);
}
function light(x,y,w,h,color){c.fillStyle=color;c.fillRect(x,y,w,h)}
const sky=c.createLinearGradient(0,0,0,120);
["#101c30","#214262","#487993","#dfa573","#3f526c"].forEach((col,i)=>sky.addColorStop(i/4,col));
light(0,0,512,128,sky);glow(327,42,110,"#76ddffad","#2c8eff00");
for(let i=0;i<121;i++)light(random()*512,random()*60,1.3,1.1,"#e1faff91");
c.fillStyle="#ceecf4";c.beginPath();c.arc(327,42,19,0,Math.PI*2);c.fill();
for(let i=0;i<47;i++){
  const x=random()*510,y=25+random()*54;
  c.save();c.translate(x,y);c.scale(1,.047+random()*.045);
  glow(0,0,random()*72+12,"#ffc5a55a","#ffd7b500");c.restore();
}
function ridge(points,col,depth){
  let s="M0 128";
  for(let i=1;i<points.length;i++){
    const [x0,y0]=points[i-1],[x1,y1]=points[i];
    for(let x=x0;x<x1;x+=2)s+="L"+x+" "+(y0+(x-x0)/(x1-x0)*(y1-y0)+random()*depth);
  }
  fill(s+"L512 128Z",col);
}
ridge([[0,56],[198,38],[230,67],[260,46],[270,54],[284,45],[310,69],[322,65],[349,77],[380,42],[388,47],[423,25],[466,72],[512,48]],"#42607a",4);
ridge([[0,82],[144,25],[180,54],[195,41],[241,80],[253,72],[298,88],[347,70],[358,80],[414,53],[470,75],[512,42]],"#223d59",3.5);
ridge([[0,88],[191,63],[245,96],[268,91],[292,105],[350,88],[385,71],[409,57],[459,85],[476,81],[512,59]],"#182c46",4);
function pine(x,y,h,col){
  c.save();c.translate(x,y);c.scale(h/36,h/36);
  fill("M0-36L4-22 2-23 6-14 3-15 8-7 4-9 10-2 2-4 1 1-1 1-2-4-10-2-5-9-8-7-3-15-6-14-2-24-4-22Z",col);
  c.restore();
}
for(let i=0;i<110;i++){
  const x=180+random()*332;
  pine(x,125-Math.abs(324-x)*.24-random()*9,5+random()*20,"#12263a");
}
function tower(x,y,k){
  c.save();c.translate(x,y);c.scale(k,k);
  fill("M-12 65L-10 2H10L12 65ZM-14 1H14L11 7H-11Z","#0c1a2a");
  fill("M-17 0Q-7-2 0-28Q6-5 17 0Z","#091726");
  fill("M-17 0Q-7-2 0-28L-4-6Z","#38627b");
  light(-.7,-40,1.4,17,"#13283d");
  fill("M0-40L-13-37-23-40-18-34-21-31-9-30 0-33Z","#dda356");
  for(let i=-1;i<=1;i++)light(i*6-1,8,2,6,"#ffdf95");
  light(-1,23,2,6,"#ffbb6c");glow(-3,12,17,"#ff9b2c5e","#ed801000");
  c.restore();
}
tower(385,65,.66);tower(420,48,1);tower(448,73,.56);
ridge([[0,87],[145,73],[205,85],[244,100],[304,119],[353,104],[383,84],[409,80],[437,87],[470,79],[510,61],[512,60]],"#0c1828",3);
for(let i=0;i<40;i++)pine(470+random()*45,103,23+random()*61,"#0b1725");
for(let i=0;i<37;i++)pine(130+random()*110,112,11+random()*46,"#0e1b2c");
const shade=c.createLinearGradient(0,0,0,128);
shade.addColorStop(0,"#17213144");shade.addColorStop(.6,"#1d242f15");shade.addColorStop(1,"#1d242fff");
light(0,0,512,128,shade);
const fade=c.createLinearGradient(0,0,512,0);
fade.addColorStop(0,"#0000");fade.addColorStop(.23,"#0001");fade.addColorStop(.61,"#000c");fade.addColorStop(1,"#000b");
c.globalCompositeOperation="destination-in";light(0,0,512,128,fade);
save(horizon,"Horizon");
