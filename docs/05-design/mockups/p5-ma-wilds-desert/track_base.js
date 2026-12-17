/* 雨林秘境 · 狂野荒野赛道场景（覆盖 diorama 的场景层，保留 HUD / 棋子 / 跳格 / 骰子） */
const J={
  ink:'#14261b', ink2:'#2a4a37',
  leafDeep:'#0e3326', leafDark:'#15442f', leaf:'#1f5a3c', leafMid:'#2e7350', leafLight:'#5b9a63', leafGlow:'#a9c86b',
  moss:'#6b9a4e', fern:'#3e8058', ground:'#3c7a54',
  earth:'#bd9161', earthLight:'#dab986', earthDark:'#7a5a3d',
  waterDark:'#1b555c', water:'#2f8787', waterLight:'#8fd9c6', foam:'#e4f6ea',
  rock:'#7a8980', rockLight:'#a8b3a6', rockDark:'#43574c',
  wood:'#7a5a39', woodDark:'#4a3522', woodLight:'#b08a58',
  gold:'#e6b548', goldLight:'#ffe29a', goldDark:'#a56d26',
  cream:'#f2e3c0',
  lion:'#d7a24a', lionLight:'#f0cf87', lionDark:'#a56e2e', mane:'#8a5127', maneLight:'#b67638',
  tiger:'#e2863c', tigerLight:'#f4d5a0', tigerDark:'#3a2214',
  elephant:'#7d8b94', elephantDark:'#55636c', elephantLight:'#a6b1b4',
  pink:'#e59a8e', violet:'#8d6aa1', yellow:'#f2d06b'
};

const TIGER_BODY='M -18 -24 C -12 -30 0 -31 13 -29 C 25 -28 34 -23 34 -16 C 34 -10 28 -7 18 -8 C 8 -6 -2 -8 -11 -13 C -17 -16 -20 -20 -18 -24 Z';

/* ---------- 基础滤镜 / 渐变 ---------- */
function defsSVG(){
  return `<defs>
    <filter id="${P}-wob" x="-12%" y="-12%" width="124%" height="124%">
      <feTurbulence type="fractalNoise" baseFrequency="0.032" numOctaves="2" seed="11" result="n"/>
      <feDisplacementMap in="SourceGraphic" in2="n" scale="2.2" xChannelSelector="R" yChannelSelector="G"/>
    </filter>
    <filter id="${P}-wob2" x="-15%" y="-15%" width="130%" height="130%">
      <feTurbulence type="fractalNoise" baseFrequency="0.055" numOctaves="2" seed="4" result="n"/>
      <feDisplacementMap in="SourceGraphic" in2="n" scale="1.4" xChannelSelector="R" yChannelSelector="G"/>
    </filter>
    <filter id="${P}-blur" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="1.4"/></filter>
    <filter id="${P}-grain" x="0" y="0" width="375" height="812" filterUnits="userSpaceOnUse">
      <feTurbulence type="fractalNoise" baseFrequency="0.85" numOctaves="3" seed="3" stitchTiles="stitch"/>
      <feColorMatrix type="matrix" values="0 0 0 0 0.05 0 0 0 0 0.10 0 0 0 0 0.07 0.9 0 0 0 -0.25"/>
    </filter>
    <filter id="${P}-stain" x="0" y="0" width="375" height="812" filterUnits="userSpaceOnUse">
      <feTurbulence type="fractalNoise" baseFrequency="0.012 0.02" numOctaves="3" seed="5"/>
      <feColorMatrix type="matrix" values="0 0 0 0 0.07 0 0 0 0 0.13 0 0 0 0 0.09 0.8 0 0 0 -0.18"/>
    </filter>
    <linearGradient id="${P}-sky" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#2f7f7f"/>
      <stop offset=".52" stop-color="#7fc2b2"/>
      <stop offset="1" stop-color="#f6e3a2"/>
    </linearGradient>
    <linearGradient id="${P}-ground" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#78a85c"/>
      <stop offset=".28" stop-color="#4f8d5e"/>
      <stop offset=".62" stop-color="#2f6a4d"/>
      <stop offset="1" stop-color="#143d2f"/>
    </linearGradient>
    <linearGradient id="${P}-water" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#8fdcc8"/>
      <stop offset=".45" stop-color="#3f9993"/>
      <stop offset="1" stop-color="#1f5d68"/>
    </linearGradient>
    <linearGradient id="${P}-fall" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#ffffff" stop-opacity=".92"/>
      <stop offset=".5" stop-color="#c9f2e3" stop-opacity=".8"/>
      <stop offset="1" stop-color="#e4f9ee" stop-opacity=".25"/>
    </linearGradient>
    <radialGradient id="${P}-sun" cx="50%" cy="50%" r="50%">
      <stop offset="0" stop-color="#fff1b8" stop-opacity=".92"/>
      <stop offset=".42" stop-color="#ffe0a0" stop-opacity=".42"/>
      <stop offset="1" stop-color="#ffdc93" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="${P}-vig" cx="50%" cy="42%" r="78%">
      <stop offset="55%" stop-color="#06130d" stop-opacity="0"/>
      <stop offset="100%" stop-color="#06130d" stop-opacity=".5"/>
    </radialGradient>
    <clipPath id="${P}-tigerClip"><path d="${TIGER_BODY}"/></clipPath>
  </defs>`;
}

/* ---------- 小工具 / 植物 ---------- */
function jLeaf(x,y,len,w,rot,fill,opts){
  opts=opts||{};
  const stroke=opts.stroke===undefined?J.ink:opts.stroke;
  const sw=opts.sw===undefined?1.0:opts.sw;
  const o=opts.opacity===undefined?1:opts.opacity;
  const bend=opts.bend===undefined?0.34:opts.bend;
  const d=`M 0 0 Q ${(len*bend).toFixed(1)} ${(-w).toFixed(1)} ${len.toFixed(1)} 0 Q ${(len*bend).toFixed(1)} ${w.toFixed(1)} 0 0 Z`;
  return `<g transform="translate(${x} ${y}) rotate(${rot})" opacity="${o}"><path d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${sw}" stroke-linejoin="round"/><path d="M ${(len*0.08).toFixed(1)} 0 Q ${(len*0.5).toFixed(1)} ${(-w*0.08).toFixed(1)} ${(len*0.92).toFixed(1)} 0" fill="none" stroke="${stroke}" stroke-width="${Math.max(0.5,sw*0.55)}" opacity=".4"/></g>`;
}
function jGrass(x,y,s,col){
  return `<g transform="translate(${x} ${y}) scale(${s})" fill="none" stroke="${col}" stroke-width="1.4" stroke-linecap="round" opacity=".9"><path d="M 0 0 Q -3 -6 -8 -10 M 0 0 Q -1 -9 -2 -16 M 0 0 Q 3 -8 8 -12 M 0 0 Q 1 -10 4 -18 M 0 0 Q -5 -5 -11 -6 M 0 0 Q 5 -5 11 -7"/></g>`;
}
function jFern(x,y,s,col){
  const fronds=[[-54,16],[-26,21],[2,19],[30,17],[56,14]];
  let out=`<g transform="translate(${x} ${y}) scale(${s})">`;
  fronds.forEach(([rot,len])=>{
    out+=`<g transform="rotate(${rot})"><path d="M 0 0 Q ${(len*0.35).toFixed(1)} ${(-len*0.55).toFixed(1)} ${len.toFixed(1)} ${(-len*0.35).toFixed(1)}" fill="none" stroke="${col}" stroke-width="1.5" stroke-linecap="round"/>`;
    for(let i=1;i<=5;i++){
      const t=i/6, px=len*t*0.78, py=-Math.sin(t*Math.PI*0.7)*len*0.36, lw=len*0.19*(1-t*0.3);
      out+=`<path d="M ${px.toFixed(1)} ${py.toFixed(1)} Q ${(px+lw*0.8).toFixed(1)} ${(py-lw*0.7).toFixed(1)} ${(px+lw*1.65).toFixed(1)} ${(py-lw*0.3).toFixed(1)} Q ${(px+lw*0.8).toFixed(1)} ${(py+lw*0.05).toFixed(1)} ${px.toFixed(1)} ${py.toFixed(1)} Z" fill="${col}" opacity=".92"/>`;
      out+=`<path d="M ${px.toFixed(1)} ${(py+1.2).toFixed(1)} Q ${(px+lw*0.7).toFixed(1)} ${(py+lw*0.75).toFixed(1)} ${(px+lw*1.35).toFixed(1)} ${(py+lw*0.55).toFixed(1)} Q ${(px+lw*0.65).toFixed(1)} ${(py+1.5).toFixed(1)} ${px.toFixed(1)} ${(py+1.2).toFixed(1)} Z" fill="${col}" opacity=".7"/>`;
    }
    out+='</g>';
  });
  out+='</g>';
  return out;
}
function jFlower(x,y,s,col){
  return `<g transform="translate(${x} ${y}) scale(${s})">
    <path d="M 0 0 Q -1 -5 0 -9" fill="none" stroke="${J.leafDark}" stroke-width="1.4" stroke-linecap="round"/>
    <path d="M 0 -3 Q 4 -6 6 -5 Q 4 -2 0 -3 Z" fill="${J.leafMid}"/>
    <circle cx="-3" cy="-10" r="1.9" fill="${col}"/><circle cx="3" cy="-10" r="1.9" fill="${col}"/>
    <circle cx="0" cy="-12.6" r="1.9" fill="${col}"/><circle cx="0" cy="-7.4" r="1.9" fill="${col}"/>
    <circle cx="0" cy="-10" r="1.4" fill="${J.yellow}"/>
  </g>`;
}
function jMushroom(x,y,s,cap){
  return `<g transform="translate(${x} ${y}) scale(${s})">
    <path d="M -1.6 0 L -1.2 -5 L 1.2 -5 L 1.6 0 Z" fill="${J.cream}" stroke="${J.ink}" stroke-width=".8"/>
    <path d="M -6 -5 Q -5 -12 0 -12 Q 5 -12 6 -5 Z" fill="${cap||J.pink}" stroke="${J.ink}" stroke-width="1" stroke-linejoin="round"/>
    <circle cx="-2.4" cy="-8" r="1" fill="${J.cream}"/><circle cx="2" cy="-7.2" r=".8" fill="${J.cream}"/>
  </g>`;
}
function jRock(x,y,w,h,col,opts){
  opts=opts||{};
  const c=col||J.rock;
  const moss=opts.moss!==false;
  return `<g transform="translate(${x} ${y}) rotate(${opts.rot||0})">
    <ellipse cx="2" cy="1" rx="${(w*0.56).toFixed(1)}" ry="${Math.max(2.4,h*0.18).toFixed(1)}" fill="#06130d" opacity=".28"/>
    <path d="M ${(-w*0.5).toFixed(1)} 0 Q ${(-w*0.56).toFixed(1)} ${(-h*0.52).toFixed(1)} ${(-w*0.3).toFixed(1)} ${(-h*0.92).toFixed(1)} Q ${(w*0.02).toFixed(1)} ${(-h*1.08).toFixed(1)} ${(w*0.34).toFixed(1)} ${(-h*0.82).toFixed(1)} Q ${(w*0.58).toFixed(1)} ${(-h*0.34).toFixed(1)} ${(w*0.5).toFixed(1)} 0 Z" fill="${c}" stroke="${J.ink}" stroke-width="1.5" stroke-linejoin="round"/>
    <path d="M ${(-w*0.34).toFixed(1)} ${(-h*0.7).toFixed(1)} Q ${(-w*0.08).toFixed(1)} ${(-h*0.98).toFixed(1)} ${(w*0.2).toFixed(1)} ${(-h*0.76).toFixed(1)} Q ${(-w*0.06).toFixed(1)} ${(-h*0.55).toFixed(1)} ${(-w*0.34).toFixed(1)} ${(-h*0.7).toFixed(1)} Z" fill="#ffffff" opacity=".13"/>
    ${moss?`<path d="M ${(-w*0.38).toFixed(1)} ${(-h*0.86).toFixed(1)} Q ${(-w*0.1).toFixed(1)} ${(-h*1.04).toFixed(1)} ${(w*0.18).toFixed(1)} ${(-h*0.88).toFixed(1)} Q ${(w*0.02).toFixed(1)} ${(-h*0.72).toFixed(1)} ${(-w*0.3).toFixed(1)} ${(-h*0.74).toFixed(1)} Z" fill="${J.moss}" opacity=".55"/>`:''}
  </g>`;
}
function jLily(x,y,s,col){
  return `<g transform="translate(${x} ${y}) scale(${s})">
    <ellipse rx="8.2" ry="3.2" fill="${J.leafMid}" stroke="${J.ink}" stroke-width="1" opacity=".95"/>
    <path d="M 0 0 L 6.4 -1.2" stroke="${J.leafDark}" stroke-width="1" stroke-linecap="round"/>
    <path d="M -5.2 -1 Q -2.6 -3.2 0 -1.2" fill="none" stroke="${J.leafLight}" stroke-width=".8" opacity=".7"/>
    ${col?`<g transform="translate(2.2 -2.2) scale(.62)">${jFlower(0,0,1,col)}</g>`:''}
  </g>`;
}
function jRipple(x,y,s){
  return `<g transform="translate(${x} ${y}) scale(${s})" fill="none" stroke="${J.foam}" stroke-width="1.1" stroke-linecap="round" opacity=".5"><path d="M -8 0 Q -4 -2.2 0 0 Q 4 2.2 8 0"/><path d="M -4 3 Q 0 1 4 3" opacity=".7"/></g>`;
}
function jVine(x1,y1,x2,y2,seed){
  const r=mulberry32(seed||91);
  const mx=(x1+x2)/2+(r()*10-5);
  let s=`<path d="M ${x1} ${y1} Q ${mx.toFixed(1)} ${((y1+y2)/2).toFixed(1)} ${x2} ${y2}" fill="none" stroke="${J.leafDark}" stroke-width="1.6" stroke-linecap="round"/>`;
  const n=4;
  for(let i=1;i<=n;i++){
    const t=i/(n+0.5), x=x1+(x2-x1)*t+(mx-x1)*0.5*4*t*(1-t), y=y1+(y2-y1)*t+(r()*4-2);
    s+=jLeaf(x.toFixed(1),y.toFixed(1),6.5,2.4,r()<.5?140:40,r()<.5?J.leafMid:J.leafLight,{stroke:J.ink,sw:.5});
  }
  return s;
}

/* ---------- 动物 ---------- */
function jFlyingParrot(x,y,s,rot,body,wing){
  body=body||'#d85a36'; wing=wing||'#3f7fa0';
  return `<g transform="translate(${x} ${y}) rotate(${rot}) scale(${s})">
    <path d="M -12 2 Q -2 -4 8 -1 Q 2 4 -12 2 Z" fill="${body}" stroke="${J.ink}" stroke-width="1"/>
    <path d="M 0 -1 Q 8 -14 20 -12 Q 15 -3 6 0 Z" fill="${wing}" stroke="${J.ink}" stroke-width="1"/>
    <path d="M 2 -1 Q 11 -9 20 -6 Q 13 0 5 2 Z" fill="${J.yellow}" stroke="${J.ink}" stroke-width=".9"/>
    <path d="M -12 2 L -22 7 L -15 0 Z" fill="${body}" stroke="${J.ink}" stroke-width="1"/>
    <circle cx="-10" cy="1" r="1" fill="${J.ink}"/>
  </g>`;
}
function jToucan(x,y,s,flip){
  return `<g transform="translate(${x} ${y}) scale(${flip?-s:s} ${s})">
    <ellipse cx="0" cy="0" rx="8" ry="10" fill="#1e2a2b" stroke="${J.ink}" stroke-width="1.2"/>
    <path d="M -6 0 Q -7 7 -1 9 Q 5 8 5 1 Z" fill="#f2d77a" stroke="${J.ink}" stroke-width="1"/>
    <path d="M -5 -3 Q -20 -8 -30 -1 Q -20 5 -5 1 Z" fill="#e99b34" stroke="${J.ink}" stroke-width="1.2"/>
    <path d="M -27 -1 Q -18 -4 -7 -1" fill="none" stroke="#b04c25" stroke-width="1.1"/>
    <path d="M -2 -9 Q -6 -3 -5 0" fill="#3a8a86" stroke="${J.ink}" stroke-width=".9"/>
    <circle cx="-3" cy="-3" r="1.3" fill="#f2e3c0"/><circle cx="-3" cy="-3" r=".7" fill="${J.ink}"/>
    <path d="M 2 10 L 2 15 M 6 10 L 7 14" stroke="${J.ink}" stroke-width="1.2" stroke-linecap="round"/>
  </g>`;
}
function jMonkey(x,y,s,flip){
  return `<g transform="translate(${x} ${y}) scale(${flip?-s:s} ${s})">
    <path d="M 5 5 Q 16 8 12 16 Q 9 21 4 17" fill="none" stroke="#7a4d2e" stroke-width="2.6" stroke-linecap="round"/>
    <path d="M -6 -2 Q -12 -12 -8 -20" fill="none" stroke="#8c5c36" stroke-width="3.6" stroke-linecap="round"/>
    <path d="M 6 -2 Q 12 -12 8 -20" fill="none" stroke="#8c5c36" stroke-width="3.6" stroke-linecap="round"/>
    <path d="M -5 6 Q -9 14 -4 18 Q 1 20 5 15 Q 6 9 3 5 Z" fill="#8c5c36" stroke="${J.ink}" stroke-width="1.2"/>
    <ellipse cx="0" cy="0" rx="7.5" ry="9" fill="#8c5c36" stroke="${J.ink}" stroke-width="1.3"/>
    <ellipse cx="0" cy="1" rx="4.4" ry="6" fill="#b38253" opacity=".8"/>
    <circle cx="0" cy="-12" r="7" fill="#a06a3c" stroke="${J.ink}" stroke-width="1.4"/>
    <circle cx="-7" cy="-13" r="2.5" fill="#8c5c36" stroke="${J.ink}" stroke-width="1.1"/>
    <circle cx="7" cy="-13" r="2.5" fill="#8c5c36" stroke="${J.ink}" stroke-width="1.1"/>
    <ellipse cx="0" cy="-11" rx="4.7" ry="4.9" fill="#f0c997" stroke="${J.ink}" stroke-width=".8"/>
    <circle cx="-1.9" cy="-12" r=".95" fill="${J.ink}"/><circle cx="1.9" cy="-12" r=".95" fill="${J.ink}"/>
    <path d="M -2 -9 Q 0 -7.5 2 -9" fill="none" stroke="${J.ink}" stroke-width=".9" stroke-linecap="round"/>
  </g>`;
}
function jLion(x,y,s,flip){
  return `<g transform="translate(${x} ${y}) scale(${flip?-s:s} ${s})">
    <ellipse cx="4" cy="1" rx="46" ry="6" fill="#06130d" opacity=".3"/>
    <path d="M 34 -9 Q 52 -8 50 -26 Q 49 -33 43 -34" fill="none" stroke="${J.lion}" stroke-width="4" stroke-linecap="round"/>
    <path d="M 42 -36 Q 50 -45 56 -36 Q 51 -31 45 -31 Z" fill="${J.mane}" stroke="${J.ink}" stroke-width="1.4" stroke-linejoin="round"/>
    <path d="M -4 -9 Q -7 -2 -9 1 L -2 1 Q 0 -4 2 -9 Z" fill="${J.lionDark}" stroke="${J.ink}" stroke-width="1.4"/>
    <path d="M 22 -8 Q 24 -2 26 1 L 33 1 Q 32 -4 30 -9 Z" fill="${J.lionDark}" stroke="${J.ink}" stroke-width="1.4"/>
    <path d="M -12 -18 Q -4 -25 15 -24 Q 34 -24 42 -15 Q 46 -8 39 -3 Q 28 3 6 2 Q -10 2 -15 -4 Q -18 -11 -12 -18 Z" fill="${J.lion}" stroke="${J.ink}" stroke-width="1.8" stroke-linejoin="round"/>
    <path d="M 20 -21 Q 31 -16 34 -7 Q 26 -3 17 -5 Q 10 -11 14 -19 Z" fill="${J.lionDark}" opacity=".35"/>
    <path d="M -11 -10 Q -14 -3 -17 1 L -9 1 Q -6 -4 -4 -12 Z" fill="${J.lion}" stroke="${J.ink}" stroke-width="1.5"/>
    <path d="M -17 1 Q -15 -2 -12 0" fill="none" stroke="${J.ink}" stroke-width="1"/>
    <path d="M 24 -4 Q 30 -1 37 0 L 36 -3 Q 30 -6 25 -8 Z" fill="${J.lion}" stroke="${J.ink}" stroke-width="1.4"/>
    <path d="M -40 -19 Q -47 -31 -35 -38 Q -37 -50 -24 -50 Q -17 -60 -6 -52 Q 6 -54 8 -41 Q 15 -31 5 -22 Q 7 -10 -6 -8 Q -16 1 -28 -6 Q -40 -5 -40 -19 Z" fill="${J.mane}" stroke="${J.ink}" stroke-width="1.9" stroke-linejoin="round"/>
    <path d="M -34 -16 Q -39 -25 -31 -31 M -24 -13 Q -28 -24 -22 -40 M -11 -14 Q -14 -26 -8 -45 M -2 -18 Q 0 -27 -2 -35 M -38 -38 Q -30 -43 -26 -39 M -37 -26 Q -32 -24 -29 -28 M -8 -52 Q -3 -46 -7 -40 M -2 -9 Q -5 -14 -13 -12" fill="none" stroke="${J.lionDark}" stroke-width="1.5" stroke-linecap="round" opacity=".8"/>
    <path d="M -36 -35 Q -30 -44 -24 -42 M -18 -50 Q -11 -47 -10 -42" fill="none" stroke="${J.maneLight}" stroke-width="1.4" stroke-linecap="round" opacity=".8"/>
    <path d="M -37 -39 Q -42 -48 -33 -47 Q -29 -45 -29 -41 Z" fill="${J.lion}" stroke="${J.ink}" stroke-width="1.4" stroke-linejoin="round"/>
    <path d="M -19 -48 Q -14 -56 -8 -48 Q -10 -43 -14 -43 Z" fill="${J.lion}" stroke="${J.ink}" stroke-width="1.4" stroke-linejoin="round"/>
    <ellipse cx="-24" cy="-28" rx="12.5" ry="12" fill="${J.lionLight}" stroke="${J.ink}" stroke-width="1.6"/>
    <ellipse cx="-27" cy="-22" rx="8.2" ry="6" fill="#f8e6bd" opacity=".95"/>
    <path d="M -32 -31 Q -29 -33 -26 -31 M -21 -31 Q -18 -33 -15 -31" fill="none" stroke="${J.ink}" stroke-width="1.2" stroke-linecap="round"/>
    <circle cx="-29" cy="-29.6" r="1.3" fill="${J.ink}"/><circle cx="-18.2" cy="-29.6" r="1.3" fill="${J.ink}"/>
    <path d="M -28 -24.5 L -23 -24.5 L -25.5 -21.5 Z" fill="${J.ink}"/>
    <path d="M -25.5 -21.5 Q -27 -19.4 -29.2 -20.1 M -25.5 -21.5 Q -24 -19.4 -21.8 -20.1" fill="none" stroke="${J.ink}" stroke-width="1" stroke-linecap="round"/>
    <path d="M -33 -22 L -40 -24 M -33 -21 L -40 -19 M -18 -22 L -11 -24 M -18 -21 L -11 -19" fill="none" stroke="${J.ink}" stroke-width=".7" opacity=".65"/>
  </g>`;
}
function jTiger(x,y,s,flip){
  return `<g transform="translate(${x} ${y}) scale(${flip?-s:s} ${s})">
    <ellipse cx="2" cy="1" rx="36" ry="4.6" fill="#06130d" opacity=".28"/>
    <path d="M 30 -20 C 44 -14 48 -28 40 -34 C 37 -36 34 -34 35 -31" fill="none" stroke="${J.tiger}" stroke-width="3.6" stroke-linecap="round"/>
    <path d="M 39 -30 Q 43 -34 46 -31" fill="none" stroke="${J.tigerDark}" stroke-width="2.2" stroke-linecap="round"/>
    <path d="M 35 -15 Q 38 -18 42 -17 M 31 -22 Q 35 -25 39 -23" fill="none" stroke="${J.tigerDark}" stroke-width="1.8" stroke-linecap="round"/>
    <path d="M 20 -13 Q 22 -5 21 0 L 28 0 Q 29 -5 29 -14 Z" fill="${J.tigerDark}" stroke="${J.ink}" stroke-width="1.2"/>
    <path d="M 35 -14 Q 37 -5 36 1 L 43 1 Q 44 -6 43 -16 Z" fill="${J.tigerDark}" stroke="${J.ink}" stroke-width="1.2"/>
    <path d="M -12 -15 Q -14 -5 -16 -1 L -9 -1 Q -7 -7 -5 -17 Z" fill="${J.tigerDark}" stroke="${J.ink}" stroke-width="1.2"/>
    <path d="${TIGER_BODY}" fill="${J.tiger}" stroke="${J.ink}" stroke-width="1.7" stroke-linejoin="round"/>
    <g clip-path="url(#${P}-tigerClip)">
      <path d="M -12 0 Q 6 -6 28 -10 L 20 6 L -18 6 Z" fill="${J.tigerLight}" opacity=".95"/>
      <path d="M -10 -30 Q -6 -20 -10 -10 L -6 -9 Q -2 -20 -5 -31 Z" fill="${J.tigerDark}"/>
      <path d="M 0 -32 Q 4 -21 0 -9 L 4 -9 Q 8 -20 5 -31 Z" fill="${J.tigerDark}"/>
      <path d="M 10 -31 Q 14 -21 11 -7 L 15 -8 Q 19 -20 15 -30 Z" fill="${J.tigerDark}"/>
      <path d="M 21 -29 Q 24 -20 22 -7 L 26 -9 Q 29 -20 26 -26 Z" fill="${J.tigerDark}"/>
      <path d="M 12 -28 Q 18 -18 26 -15 Q 18 -15 10 -18 Z" fill="${J.tigerDark}" opacity=".9"/>
      <path d="M 4 -24 Q 11 -14 20 -11 Q 10 -10 2 -14 Z" fill="${J.tigerDark}" opacity=".9"/>
    </g>
    <path d="M -7 -13 Q -8 -4 -10 1 L -2 1 Q 0 -5 2 -15 Z" fill="${J.tiger}" stroke="${J.ink}" stroke-width="1.3"/>
    <path d="M -10 1 Q -7 -2 -4 1 M 2 1 Q 5 -2 8 1" fill="none" stroke="${J.ink}" stroke-width=".9"/>
    <circle cx="-25" cy="-25" r="10.5" fill="${J.tiger}" stroke="${J.ink}" stroke-width="1.6"/>
    <path d="M -33 -31 Q -37 -39 -29 -36 Q -27 -34 -27 -31 Z" fill="${J.tiger}" stroke="${J.ink}" stroke-width="1.2"/>
    <path d="M -19 -33 Q -15 -40 -12 -33 Q -14 -30 -17 -29 Z" fill="${J.tiger}" stroke="${J.ink}" stroke-width="1.2"/>
    <ellipse cx="-29" cy="-21" rx="6.4" ry="4.8" fill="${J.tigerLight}" opacity=".95"/>
    <path d="M -28 -35 L -26 -27 M -23 -34 L -23 -28 M -33 -29 L -30 -26" fill="none" stroke="${J.tigerDark}" stroke-width="1.2" stroke-linecap="round"/>
    <path d="M -31 -26 Q -28 -28 -25 -26" fill="none" stroke="${J.ink}" stroke-width="1.1" stroke-linecap="round"/>
    <circle cx="-28" cy="-24.8" r="1.15" fill="${J.ink}"/>
    <path d="M -35 -23 L -31 -22.4 L -32 -20.5 Z" fill="${J.ink}"/>
    <path d="M -32 -20.5 Q -30 -18.6 -28 -19.6" fill="none" stroke="${J.ink}" stroke-width=".9" stroke-linecap="round"/>
    <path d="M -34 -20 L -40 -21 M -33 -18.6 L -38 -17.4" fill="none" stroke="${J.ink}" stroke-width=".6" opacity=".6"/>
  </g>`;
}
function jElephant(x,y,s,flip){
  return `<g transform="translate(${x} ${y}) scale(${flip?-s:s} ${s})">
    <ellipse cx="8" cy="2" rx="48" ry="7.5" fill="#06130d" opacity=".3"/>
    <path d="M 52 -34 Q 62 -24 58 -8" fill="none" stroke="${J.elephantDark}" stroke-width="3.4" stroke-linecap="round"/>
    <path d="M 58 -8 Q 60 -2 54 -3" fill="none" stroke="${J.elephantDark}" stroke-width="2" stroke-linecap="round"/>
    <path d="M -6 -18 L -8 0 L 2 0 L 4 -18 Z" fill="${J.elephantDark}" stroke="${J.ink}" stroke-width="1.3"/>
    <path d="M 32 -18 L 31 0 L 41 0 L 43 -20 Z" fill="${J.elephantDark}" stroke="${J.ink}" stroke-width="1.3"/>
    <path d="M -24 -42 Q -24 -62 2 -60 Q 28 -62 46 -48 Q 60 -38 56 -20 Q 52 -8 34 -10 L -2 -12 Q -24 -14 -24 -42 Z" fill="${J.elephant}" stroke="${J.ink}" stroke-width="1.8" stroke-linejoin="round"/>
    <path d="M 40 -46 Q 50 -36 48 -20 L 40 -18 Q 44 -34 34 -46 Z" fill="${J.elephantLight}" opacity=".35"/>
    <path d="M 4 -16 L 3 0 L 15 0 L 18 -18 Z" fill="${J.elephant}" stroke="${J.ink}" stroke-width="1.4"/>
    <path d="M 36 -18 L 35 0 L 47 0 L 50 -22 Z" fill="${J.elephant}" stroke="${J.ink}" stroke-width="1.4"/>
    <path d="M 3 0 q 3 -2 6 0 M 35 0 q 3 -2 6 0" fill="none" stroke="${J.ink}" stroke-width=".9"/>
    <ellipse cx="-28" cy="-40" rx="24" ry="25" fill="${J.elephant}" stroke="${J.ink}" stroke-width="1.8"/>
    <path d="M -20 -52 Q -2 -66 -6 -42 Q -10 -20 -28 -22 Q -22 -34 -20 -52 Z" fill="${J.elephantDark}" stroke="${J.ink}" stroke-width="1.5"/>
    <path d="M -15 -50 Q -7 -46 -9 -32 Q -12 -24 -22 -25" fill="none" stroke="${J.elephantLight}" stroke-width="1" opacity=".45"/>
    <path d="M -46 -32 Q -52 -18 -46 -4 Q -42 6 -48 12 Q -55 16 -59 8" fill="none" stroke="${J.elephant}" stroke-width="9" stroke-linecap="round"/>
    <path d="M -45 -18 Q -55 -14 -57 -6 Q -50 -10 -43 -14 Z" fill="#f4e8c8" stroke="${J.ink}" stroke-width="1"/>
    <circle cx="-35" cy="-43" r="2" fill="${J.ink}"/><circle cx="-35.6" cy="-43.6" r=".6" fill="#ffffff"/>
    <path d="M -36 -30 Q -28 -26 -20 -30 M -39 -23 Q -30 -19 -22 -23" fill="none" stroke="${J.ink}" stroke-width=".9" opacity=".4"/>
  </g>`;
}

/* ---------- 远景 / 地面 / 树干 ---------- */
function jTrunk(cx,yTop,yBot,w,seed){
  const r=mulberry32(seed||7), wl=w/2;
  let s='<g>';
  s+=`<path d="M ${(cx-wl).toFixed(1)} ${yTop} Q ${(cx-wl*1.15).toFixed(1)} ${((yTop+yBot)/2).toFixed(1)} ${(cx-wl*1.25).toFixed(1)} ${(yBot-14).toFixed(1)} Q ${(cx-wl*1.8).toFixed(1)} ${(yBot-9).toFixed(1)} ${(cx-wl*2.15).toFixed(1)} ${(yBot+8).toFixed(1)} L ${(cx-wl*0.55).toFixed(1)} ${(yBot+8).toFixed(1)} Q ${(cx-wl*0.2).toFixed(1)} ${(yBot-2).toFixed(1)} ${cx.toFixed(1)} ${yBot.toFixed(1)} Q ${(cx+wl*0.3).toFixed(1)} ${(yBot-2).toFixed(1)} ${(cx+wl*0.65).toFixed(1)} ${(yBot+8).toFixed(1)} L ${(cx+wl*2.05).toFixed(1)} ${(yBot+8).toFixed(1)} Q ${(cx+wl*1.7).toFixed(1)} ${(yBot-8).toFixed(1)} ${(cx+wl*1.2).toFixed(1)} ${(yBot-16).toFixed(1)} Q ${(cx+wl*1.1).toFixed(1)} ${((yTop+yBot)/2).toFixed(1)} ${(cx+wl).toFixed(1)} ${yTop} Z" fill="#5a4935" stroke="${J.ink}" stroke-width="1.8" stroke-linejoin="round"/>`;
  for(let i=0;i<4;i++){
    const x=cx-wl*0.5+wl*(i/3), y1=yTop+16+r()*30, y2=yBot-28-r()*20, mx=(y1+y2)/2;
    s+=`<path d="M ${x.toFixed(1)} ${y1.toFixed(1)} Q ${(x+(r()-.5)*8).toFixed(1)} ${mx.toFixed(1)} ${(x+(r()-.5)*6).toFixed(1)} ${y2.toFixed(1)}" fill="none" stroke="#3d3022" stroke-width="1.1" opacity=".55"/>`;
  }
  s+=`<path d="M ${(cx-wl).toFixed(1)} ${(yBot-55).toFixed(1)} Q ${(cx-wl*1.1).toFixed(1)} ${(yBot-85).toFixed(1)} ${(cx-wl*0.2).toFixed(1)} ${(yBot-64).toFixed(1)} Q ${(cx-wl*0.05).toFixed(1)} ${(yBot-32).toFixed(1)} ${(cx-wl*0.5).toFixed(1)} ${(yBot-14).toFixed(1)} Q ${(cx-wl*0.9).toFixed(1)} ${(yBot-22).toFixed(1)} ${(cx-wl).toFixed(1)} ${(yBot-55).toFixed(1)} Z" fill="${J.moss}" opacity=".55"/>`;
  s+='</g>';
  return s;
}
function terrainSVG(){
  let s='';
  // 天空
  s+=`<rect width="375" height="162" fill="url(#${P}-sky)"/>`;
  s+=`<circle cx="92" cy="66" r="76" fill="url(#${P}-sun)"/>`;
  s+=`<circle cx="92" cy="66" r="18" fill="#fff0b8" opacity=".92"/>`;
  for(let i=0;i<9;i++){
    const a=(-168+i*20)*Math.PI/180;
    s+=`<line x1="${(92+Math.cos(a)*25).toFixed(1)}" y1="${(66+Math.sin(a)*25).toFixed(1)}" x2="${(92+Math.cos(a)*40).toFixed(1)}" y2="${(66+Math.sin(a)*40).toFixed(1)}" stroke="#fff1c2" stroke-width="1.6" stroke-linecap="round" opacity=".4"/>`;
  }
  // 薄云与雾带
  s+=`<g fill="#eef8e9" opacity=".4"><path d="M 10 112 Q 24 102 40 108 Q 54 100 72 108 Q 88 106 100 114 Z"/><path d="M 214 108 Q 230 99 250 104 Q 268 97 286 106 Q 304 104 318 112 Z"/></g>`;
  s+=`<path d="M 0 124 Q 90 108 178 120 Q 282 132 375 114 L 375 152 L 0 152 Z" fill="#e4f1da" opacity=".22"/>`;
  // 远山
  s+=`<path d="M -12 152 L -12 122 Q 26 114 44 96 Q 58 102 72 92 Q 90 108 110 112 Q 138 122 160 152 Z" fill="#5d9a8b" opacity=".62"/>`;
  s+=`<path d="M 212 152 L 226 120 Q 242 110 252 88 Q 264 94 278 82 Q 294 98 312 100 Q 340 108 388 128 L 388 152 Z" fill="#4f8c83" opacity=".7"/>`;
  s+=`<path d="M 240 151 Q 260 134 284 138 Q 304 126 328 136 Q 350 132 378 146 L 378 152 Z" fill="#3d7a6d" opacity=".6"/>`;
  // 瀑布
  s+=`<path d="M 286 86 Q 294 82 302 86 L 310 144 Q 300 150 290 143 Z" fill="url(#${P}-fall)"/>`;
  s+=`<path d="M 291 89 Q 294 112 292 140 M 298 88 Q 301 112 300 142 M 305 90 Q 307 114 306 138" fill="none" stroke="#ffffff" stroke-width="1.3" opacity=".55" stroke-linecap="round"/>`;
  s+=`<path d="M 280 86 Q 288 78 296 82 Q 304 76 312 84 Q 304 90 296 88 Q 288 91 280 86 Z" fill="#d8f0e3" opacity=".65"/>`;
  s+=`<ellipse cx="300" cy="146" rx="24" ry="7" fill="#e5f7ed" opacity=".6"/>`;
  // 中远景雨林树冠剪影
  s+=`<path d="M 0 152 L 0 122 Q 16 114 28 122 Q 38 108 54 116 Q 66 104 82 116 Q 96 110 110 120 Q 130 112 150 124 L 164 152 Z" fill="#2c6653" opacity=".85"/>`;
  s+=`<path d="M 326 152 L 330 122 Q 342 110 354 118 Q 364 108 375 118 L 375 152 Z" fill="#245a49" opacity=".85"/>`;
  s+=`<path d="M 0 152 Q 50 140 100 148 Q 160 138 220 148 Q 290 136 375 150 L 375 160 L 0 160 Z" fill="#1e4d3c"/>`;
  // 地面
  s+=`<rect y="152" width="375" height="660" fill="url(#${P}-ground)"/>`;
  const patches=[
    [60,198,95,30,'#7aa85d',.35,11],[304,196,96,30,'#5f9d62',.3,12],
    [128,288,110,26,'#79aa5d',.28,13],[270,336,110,28,'#386f53',.35,14],
    [80,390,115,28,'#6d9f5a',.28,15],[290,446,110,26,'#366a4e',.32,16],
    [198,520,145,34,'#4b8559',.34,17],[70,600,118,52,'#2e674e',.36,18],
    [296,640,118,48,'#2b6049',.3,19],[190,770,140,42,'#1c4c3b',.4,20]
  ];
  patches.forEach(p=>{ s+=`<path d="${blobPath(p[0],p[1],p[2],p[3],p[6])}" fill="${p[4]}" opacity="${p[5]}" filter="url(#${P}-wob)"/>`; });
  // 阳光斑块
  s+=`<g fill="#f3e2a2" opacity=".1" filter="url(#${P}-wob)"><path d="${blobPath(70,250,58,15,41)}"/><path d="${blobPath(160,330,52,14,42)}"/><path d="${blobPath(280,426,62,15,43)}"/><path d="${blobPath(120,606,72,22,44)}"/></g>`;
  // 斜阳
  s+=`<g opacity=".07" fill="#fff1b8"><path d="M 28 104 L 64 96 L 250 404 L 190 404 Z"/><path d="M 110 92 L 140 90 L 338 392 L 300 392 Z"/></g>`;
  // 树干
  s+=jTrunk(3,16,170,18,5);
  s+=jTrunk(373,14,168,19,6);
  s+=jTrunk(-2,490,812,24,7);
  s+=jTrunk(377,520,812,26,8);
  return s;
}

/* ---------- 水域 ---------- */
function jWaterBand(pts){
  const d=smoothPath(pts.map(p=>({x:p[0],y:p[1]})),0.35);
  let s='';
  s+=`<path d="${d}" fill="none" stroke="#12392d" stroke-width="24" stroke-linecap="round" stroke-linejoin="round" opacity=".62"/>`;
  s+=`<path d="${d}" fill="none" stroke="#2a6550" stroke-width="20" stroke-linecap="round" stroke-linejoin="round"/>`;
  s+=`<path d="${d}" fill="none" stroke="url(#${P}-water)" stroke-width="14" stroke-linecap="round" stroke-linejoin="round"/>`;
  s+=`<path d="${d}" fill="none" stroke="${J.waterLight}" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" opacity=".55" stroke-dasharray="7 13" transform="translate(0 -2)"/>`;
  return s;
}
function waterSVG(){
  let s='';
  // 左下水潭
  s+=`<path d="${blobPath(68,704,126,150,71)}" fill="#1b4b3b" opacity=".55" filter="url(#${P}-blur)"/>`;
  s+=`<path d="${blobPath(68,700,120,146,71)}" fill="#2a6651" stroke="${J.ink2}" stroke-width="2"/>`;
  s+=`<path d="${blobPath(68,702,110,136,71)}" fill="url(#${P}-water)"/>`;
  s+=`<path d="${blobPath(68,722,78,104,73)}" fill="${J.waterDark}" opacity=".35"/>`;
  s+=jRipple(24,640,1.8)+jRipple(84,704,2.2)+jRipple(20,760,1.3)+jRipple(104,772,1.1)+jRipple(126,660,1.2);
  s+=jLily(48,632,.9,J.pink)+jLily(92,676,1.1)+jLily(34,748,1.2,J.cream)+jLily(120,742,.85,J.pink)+jLily(64,786,1.0);
  // 水潭岸石 / 芦苇
  s+=jRock(150,626,22,13,J.rock)+jRock(8,700,18,12,J.rock,{rot:-8})+jRock(112,808,26,12,J.rock);
  s+=jGrass(180,664,1.3,'#2f6e4e')+jGrass(10,662,1.2,'#3d7d55')+jGrass(152,594,1.1,'#3d7d55');
  // 三段蜿蜒溪流（与赛道回折错开：上段右→左，中段左→右，下段右→左）
  s+=jWaterBand([[322,210],[286,215],[244,208],[198,215],[150,208],[100,215],[50,210],[6,213],[4,252],[5,301]]);
  s+=jWaterBand([[5,301],[45,305],[95,310],[145,304],[195,311],[245,305],[295,311],[345,305],[372,307],[374,350],[373,400]]);
  s+=jWaterBand([[373,400],[335,404],[285,399],[235,406],[185,402],[135,408],[85,402],[35,407],[6,404],[4,450],[8,510],[22,555],[50,590]]);
  // 源头小石潭
  s+=`<path d="${blobPath(322,210,14,8,55)}" fill="${J.waterDark}" opacity=".75"/>`;
  s+=`<ellipse cx="322" cy="210" rx="9" ry="4" fill="${J.waterLight}" opacity=".45"/>`;
  // 水面反光
  const rip=[[292,211],[206,211],[116,211],[64,213],[80,304],[170,306],[270,308],[330,306],[105,404],[190,405],[300,404],[60,444]];
  rip.forEach((p,i)=>s+=jRipple(p[0],p[1],0.7+(i%3)*0.18));
  // 睡莲 / 水石
  s+=jLily(268,215,.8)+jLily(132,209,.7,J.cream)+jLily(240,306,1.0,J.pink)+jLily(76,306,.8)+jLily(320,307,.85)+jLily(206,404,.95)+jLily(108,403,.72,J.cream)+jLily(332,404,.7);
  s+=jRock(302,216,14,7,J.rock)+jRock(24,301,13,7,J.rock)+jRock(350,405,14,7,J.rock)+jRock(204,304,10,5,J.rock);
  return s;
}
function pondSVG(){ return ''; }

/* ---------- 林间小径 ---------- */
function roadSVG(exportMode){
  const pts=(exportMode?tilesExact:tiles).map(t=>({x:t.x,y:t.y})).concat([{x:finish.x,y:finish.y}]);
  const d=smoothPath(pts,0.55);
  let s='';
  s+=`<path d="${d}" transform="translate(0 3)" fill="none" stroke="#06150f" stroke-width="35" stroke-linecap="round" stroke-linejoin="round" opacity=".32" filter="url(#${P}-blur)"/>`;
  s+=`<path d="${d}" fill="none" stroke="#2c513b" stroke-width="30" stroke-linecap="round" stroke-linejoin="round" opacity=".55" filter="url(#${P}-wob)"/>`;
  s+=`<path d="${d}" fill="none" stroke="${J.ink}" stroke-width="26" stroke-linecap="round" stroke-linejoin="round" opacity=".9"/>`;
  s+=`<path d="${d}" fill="none" stroke="${J.earth}" stroke-width="22" stroke-linecap="round" stroke-linejoin="round"/>`;
  s+=`<path d="${d}" fill="none" stroke="${J.earthLight}" stroke-width="13" stroke-linecap="round" stroke-linejoin="round" opacity=".55"/>`;
  s+=`<path d="${d}" fill="none" stroke="${J.earthDark}" stroke-width="1.6" stroke-dasharray="2 10" stroke-linecap="round" opacity=".55"/>`;
  // 路径上的小卵石与动物爪印
  const ts=exportMode?tilesExact:tiles;
  const r=mulberry32(808);
  ts.forEach((t,i)=>{
    if(i===0) return;
    const px=t.x+(r()*10-5), py=t.y+10*t.s+(r()*4-2);
    s+=`<ellipse cx="${px.toFixed(1)}" cy="${py.toFixed(1)}" rx="${(1.6+r()*1.2).toFixed(1)}" ry="1.1" fill="${J.earthDark}" opacity=".5"/>`;
    s+=`<ellipse cx="${(px+7+r()*4).toFixed(1)}" cy="${(py-2).toFixed(1)}" rx="1.1" ry=".8" fill="${J.earthDark}" opacity=".4"/>`;
    const midx=(t.x+pts[i+1]?.x||t.x)/2;
    const midy=((t.y+(pts[i+1]?.y||t.y))/2);
    if(i%3===1 && pts[i+1]){
      s+=`<g transform="translate(${((t.x+pts[i+1].x)/2).toFixed(1)} ${((t.y+pts[i+1].y)/2+6).toFixed(1)})" fill="${J.earthDark}" opacity=".34"><ellipse cx="-2.6" cy=".8" rx="1.7" ry="1.2"/><circle cx="-4" cy="-1.2" r=".7"/><circle cx="-1.6" cy="-2" r=".7"/><circle cx=".6" cy="-1.5" r=".7"/><ellipse cx="2.9" cy="1.2" rx="1.6" ry="1.1"/><circle cx="1.6" cy="-.8" r=".7"/><circle cx="3.9" cy="-.8" r=".7"/><circle cx="2.8" cy="-2.4" r=".7"/></g>`;
    }
  });
  return s;
}
function paperOverlay(){
  return `<rect width="375" height="812" filter="url(#${P}-stain)" opacity=".36"/><rect width="375" height="812" filter="url(#${P}-grain)" opacity=".22"/>`;
}

/* ---------- 地被植物（避开赛道、溪流与主体动物） ---------- */
function grassFieldSVG(exportMode){
  const r=mulberry32(20261217);
  const ts=exportMode?tilesExact:tiles;
  const rows=[162,258,354,450];
  const streams=[214,306,402];
  let s='';
  let placed=0, tries=0;
  while(placed<250 && tries<1800){
    tries++;
    const x=8+r()*359, y=160+r()*642;
    // 赛道行 / 回折端 / 溪流 / 图例遮挡区不种
    if(y<470){
      if(x<44||x>331) continue;
      if(rows.some(ry=>Math.abs(y-ry)<18)) continue;
      if(streams.some(sy=>Math.abs(y-sy)<13)) continue;
    }
    if(Math.hypot(x-142,y-332)<40) continue;
    if(Math.hypot(x-258,y-292)<34) continue;
    if(Math.hypot(x-252,y-720)<70) continue;
    if(Math.hypot(x-330,y-745)<38) continue;
    if(y>600 && x<200 && (Math.pow((x-68)/118,2)+Math.pow((y-700)/132,2)<1)) continue;
    if(y>740 && x>230 && x<350 && y<776) continue;
    if(ts.some(t=>Math.hypot(x-t.x,y-t.y)<24)) continue;
    if(y<470){
      const g=r();
      if(g<0.62) s+=jGrass(x,y,0.55+r()*0.35,r()<.5?'#3b7f56':'#5c9a63');
      else if(g<0.82) s+=jFern(x,y,0.34+r()*0.16,r()<.5?'#3b8058':'#4d9161');
      else if(g<0.9) s+=jFlower(x,y,0.55+r()*0.2,r()<.5?J.cream:J.pink);
      else if(g<0.95) s+=jMushroom(x,y,0.55+r()*0.2,r()<.5?J.pink:J.cream);
      else s+=jLeaf(x,y,8+r()*5,2.6,120+r()*80,'#4c8a5c',{stroke:J.ink,sw:.5,opacity:.85});
    }else{
      const g=r();
      if(g<0.44) s+=jFern(x,y,0.65+r()*0.55,r()<.5?'#2f7450':'#3f855b');
      else if(g<0.68) s+=jGrass(x,y,0.7+r()*0.5,r()<.5?'#2f7450':'#589760');
      else if(g<0.8) s+=jFlower(x,y,0.7+r()*0.25,r()<.5?J.cream:J.yellow);
      else if(g<0.9) s+=jMushroom(x,y,0.7+r()*0.35,r()<.5?J.pink:J.cream);
      else s+=jLeaf(x,y,10+r()*8,3.4,110+r()*90,r()<.5?'#2e7350':'#3f855b',{stroke:J.ink,sw:.6,opacity:.9});
    }
    placed++;
  }
  return s;
}

/* ---------- 树冠 / 动物 / 前景装饰 ---------- */
function propsSVG(){
  let s='';
  // 左上树冠
  s+=jLeaf(6,126,84,16,-56,J.leafDeep);
  s+=jLeaf(8,118,76,15,-28,J.leafDark);
  s+=jLeaf(10,132,66,14,-82,J.leafDeep);
  s+=jLeaf(14,112,62,13,-8,J.leaf);
  s+=jLeaf(20,128,76,14,-42,J.leaf);
  s+=jLeaf(24,120,70,13,-18,J.leafMid);
  s+=jLeaf(12,114,60,12,-68,J.leaf);
  s+=jLeaf(40,96,54,12,12,J.leafMid);
  s+=jLeaf(60,88,52,11,-10,J.leaf);
  s+=jLeaf(18,133,58,10,-35,J.leafLight);
  s+=jLeaf(34,122,50,9,-12,J.leafGlow,{opacity:.9});
  s+=jLeaf(10,108,46,9,-80,J.leafMid);
  s+=jLeaf(68,92,40,8,22,J.leafLight);
  // 右上树冠
  s+=jLeaf(369,126,84,16,-124,J.leafDeep);
  s+=jLeaf(367,118,76,15,-152,J.leafDark);
  s+=jLeaf(365,132,66,14,-98,J.leafDeep);
  s+=jLeaf(361,112,62,13,-172,J.leaf);
  s+=jLeaf(355,128,76,14,-138,J.leaf);
  s+=jLeaf(351,120,70,13,-162,J.leafMid);
  s+=jLeaf(359,114,60,12,-112,J.leaf);
  s+=jLeaf(333,96,54,12,-168,J.leafMid);
  s+=jLeaf(311,88,50,11,-150,J.leaf);
  s+=jLeaf(353,133,58,10,-145,J.leafLight);
  s+=jLeaf(337,122,50,9,-168,J.leafGlow,{opacity:.9});
  s+=jLeaf(365,106,46,9,-100,J.leafMid);
  s+=jLeaf(303,92,40,8,-156,J.leafLight);
  // 垂藤
  s+=jVine(44,82,40,132,31)+jVine(346,84,348,128,32)+jVine(95,78,96,100,33);
  // 猴子
  s+=jMonkey(96,111,0.66,false);
  // 长臂猿/猴子的卷尾与藤叶已由 vine 提供
  // 长喙鸟（巨嘴鸟）在右上枝头
  s+=`<path d="M 374 92 Q 356 99 316 103" fill="none" stroke="${J.woodDark}" stroke-width="4" stroke-linecap="round"/>`;
  s+=`<path d="M 374 90 Q 356 97 316 101" fill="none" stroke="${J.wood}" stroke-width="1.8" stroke-linecap="round"/>`;
  s+=jLeaf(342,95,11,3.6,-20,J.leafMid,{stroke:J.ink,sw:.5})+jLeaf(356,93,10,3.2,20,J.leafLight,{stroke:J.ink,sw:.5});
  s+=jToucan(330,98,0.72,false);
  // 远处飞鸟 / 鹦鹉
  s+=jFlyingParrot(158,112,0.55,-10)+jFlyingParrot(182,102,0.42,-18,'#d85a36','#4f8f6b');
  s+=jFlyingParrot(236,116,0.38,6,'#e3a33e','#3e7b94')+jFlyingParrot(208,122,0.3,-4,'#c95b36','#4d8b9e');
  // 岸边蕨草 / 岩石 / 小物
  s+=jRock(318,228,24,12,J.rock)+jRock(186,232,18,9,J.rock,{rot:4})+jRock(56,228,16,8,J.rock);
  s+=jFern(286,231,0.5,J.fern)+jFern(166,232,0.42,J.leafMid)+jFern(72,233,0.46,J.fern);
  s+=jFlower(304,230,0.7,J.cream)+jFlower(44,233,0.65,J.pink)+jMushroom(130,232,0.55,J.cream)+jMushroom(134,232,0.4,J.pink);
  // 捕食者：雄狮（卧在溪边岩石上）
  s+=jRock(142,340,66,11,J.rock);
  s+=jFern(104,338,0.45,J.fern)+jGrass(180,338,0.8,'#2e7350');
  s+=jLion(142,338,0.66,false);
  // 老虎（在中段溪流上侧行走）
  s+=jRock(230,298,22,8,J.rock,{rot:-4});
  s+=jTiger(258,299,0.74,false);
  s+=jFern(212,331,0.5,J.fern)+jFlower(202,334,0.7,J.yellow)+jGrass(298,331,0.7,'#2e7350');
  // 下段溪流岸
  s+=jRock(280,392,20,9,J.rock)+jRock(154,396,16,8,J.rock)+jFern(120,392,0.46,J.fern)+jFlower(70,428,0.75,J.pink)+jFlower(330,428,0.7,J.cream);
  s+=jMushroom(248,428,0.55,J.cream)+jFern(300,430,0.52,J.leafMid);
  // 中段水边小动物：翠鸟
  s+=`<g transform="translate(300,298)"><path d="M 0 0 Q 1 7 0 10" stroke="${J.ink}" stroke-width="1"/><ellipse cx="0" cy="0" rx="3.2" ry="4.2" fill="#3f8fa0" stroke="${J.ink}" stroke-width=".8"/><path d="M -2 -1 L -8 -2 L -2 1 Z" fill="#f0b648" stroke="${J.ink}" stroke-width=".6"/><circle cx="-1" cy="-1.6" r=".7" fill="#f4ead2"/></g>`;
  // 下屏前景：左下、右上及底部树冠
  s+=jLeaf(-2,566,86,18,-52,J.leafDeep)+jLeaf(2,574,80,16,-32,J.leafDark)+jLeaf(-2,584,74,15,-72,J.leaf)+jLeaf(8,598,68,14,-14,J.leafMid)+jLeaf(16,566,64,13,-88,J.leafDark)+jLeaf(30,578,54,11,-42,J.leafLight)+jLeaf(2,610,58,12,-58,J.leaf);
  s+=jLeaf(377,574,86,18,-128,J.leafDeep)+jLeaf(373,582,80,16,-148,J.leafDark)+jLeaf(377,592,74,15,-108,J.leaf)+jLeaf(367,606,68,14,-166,J.leafMid)+jLeaf(359,574,64,13,-92,J.leafDark)+jLeaf(345,586,54,11,-138,J.leafLight)+jLeaf(373,618,58,12,-122,J.leaf);
  // 大象母子在水潭右边
  s+=jRock(232,748,112,16,J.rock,{moss:true});
  s+=jElephant(252,742,0.86,false);
  s+=jElephant(328,748,0.46,false);
  s+=jFern(208,750,1.0,J.fern)+jGrass(300,748,1.1,'#2e7350');
  // 木牌
  s+=`<g transform="translate(292,786) rotate(-1.5)"><path d="M -38 14 L -34 -12 M 38 14 L 34 -12" stroke="${J.woodDark}" stroke-width="3" stroke-linecap="round"/><rect x="-52" y="-26" width="104" height="30" rx="4" fill="${J.cream}" stroke="${J.ink}" stroke-width="2"/><rect x="-48" y="-22" width="96" height="22" rx="2" fill="none" stroke="${J.wood}" stroke-width=".8" opacity=".55"/><text x="0" y="-8" text-anchor="middle" font-family="STHupo" font-size="13" fill="${J.ink}" letter-spacing="1.4">雨林秘境</text><text x="0" y="-1.2" text-anchor="middle" font-family="Cooper" font-size="5.6" fill="${J.leafMid}" letter-spacing="1.4">RAINFOREST</text><path d="${starPath(-41,-14,2.6)}" fill="${J.gold}" stroke="${J.ink}" stroke-width=".6"/><path d="${starPath(41,-14,2.6)}" fill="${J.gold}" stroke="${J.ink}" stroke-width=".6"/></g>`;
  // 底部前景灌木
  s+=jFern(20,806,1.5,J.leafMid)+jFern(352,808,1.4,J.leafMid)+jGrass(70,806,1.5,'#2e7350')+jGrass(280,808,1.4,'#2e7350');
  // 萤火虫
  const fr=mulberry32(178);
  for(let i=0;i<26;i++){
    const x=12+fr()*350, y=540+fr()*250;
    const o=(0.35+fr()*0.5).toFixed(2);
    s+=`<g transform="translate(${x.toFixed(1)} ${y.toFixed(1)})"><circle r="${(2+fr()*1.6).toFixed(1)}" fill="#ffe7a3" opacity=".12"/><circle r="1.1" fill="#ffe9a8" opacity="${o}"/></g>`;
  }
  return s;
}
function foregroundSVG(){
  let s='';
  // 顶部两角前景叶
  s+=jLeaf(-4,84,54,12,-22,J.leafMid,{opacity:.9})+jLeaf(380,86,54,12,-158,J.leafMid,{opacity:.9});
  return s;
}

/* ---------- 站号徽章 ---------- */
function jNumBadge(x,y,i,s){
  return `<g transform="translate(${x.toFixed(1)},${y.toFixed(1)}) scale(${s.toFixed(3)})">
    <ellipse cx="1.4" cy="2.2" rx="8.6" ry="5.6" fill="#06130d" opacity=".35"/>
    <ellipse cx="0" cy="0" rx="8.6" ry="5.6" fill="${J.cream}" stroke="${J.ink}" stroke-width="1.2"/>
    <path d="M -7.2 -1.6 Q 0 -5.4 7.2 -1.6" fill="none" stroke="${J.leafLight}" stroke-width="1" opacity=".65"/>
    <text x="0" y="2.9" text-anchor="middle" font-family="Cooper" font-size="8.6" font-weight="700" fill="${J.ink}">${i}</text>
  </g>`;
}
function jNumText(x,y,i,s){
  return `<text x="${x.toFixed(1)}" y="${y.toFixed(1)}" text-anchor="middle" font-family="Cooper" font-size="${(8.8*s).toFixed(1)}" font-weight="700" fill="${J.ink}" stroke="#f7edcf" stroke-width="2.6" paint-order="stroke" stroke-linejoin="round">${i}</text>`;
}

/* ---------- 特殊格：兽径 / 捕兽夹 / 宝箱 / 流沙 ---------- */
function speedPad(t,dir,label,showTag){
  showTag=showTag!==false;
  const x=t.x, y=t.y+2.6*t.s, s=t.s, flip=dir>0?1:-1;
  return `<g transform="translate(${x},${y}) scale(${s})">
    <ellipse cx="2" cy="9" rx="24" ry="6" fill="#06130d" opacity=".3" filter="url(#${P}-blur)"/>
    <g transform="rotate(${flip>0?-3:3})" filter="url(#${P}-wob2)">
      <path d="M -23 4 Q -23 -7 -10 -9.6 L 12 -10.6 Q 23 -10 23 -0.5 L 23 5 Q 23 11.5 10 12.6 L -10 13.2 Q -23 12.6 -23 4 Z" fill="#2b6a49" stroke="${J.ink}" stroke-width="2.2" stroke-linejoin="round"/>
      <path d="M -20 2 Q -20 -4.6 -9 -6.4 L 12 -7.2 Q 20.6 -6.6 20.6 -0.8 L 20.6 2.6 Q 20.6 7.6 9 8.6 L -9 9.4 Q -20 8.8 -20 2 Z" fill="#448b5d"/>
      <path d="M -15 -5.4 L 13 -6.2 M -15 6.6 L 13 5.6" fill="none" stroke="#d9efb0" stroke-width="1" opacity=".55" stroke-dasharray="3 3"/>
      <g fill="#f6db8a" stroke="${J.ink}" stroke-width=".65">
        <ellipse cx="-11" cy="-1" rx="2" ry="1.5"/><circle cx="-13" cy="-3" r=".8"/><circle cx="-10.8" cy="-3.6" r=".8"/><circle cx="-9" cy="-3" r=".8"/>
        <ellipse cx="-2" cy="0" rx="1.7" ry="1.3"/><circle cx="-3.7" cy="-2" r=".7"/><circle cx="-1.8" cy="-2.4" r=".7"/><circle cx="-.1" cy="-2" r=".7"/>
      </g>
      <g transform="scale(${flip},1)" fill="${J.goldLight}" stroke="${J.ink}" stroke-width="1.2" stroke-linejoin="round">
        <path d="M 2 -2 L 8 -6 L 8 -3 L 16 -3 L 16 -7 L 23 -1 L 16 5 L 16 2 L 8 2 L 8 5 Z"/>
      </g>
      <path d="M ${flip>0?-30:-30} -4 L ${flip>0?-37:-37} -6 M ${flip>0?-29:-29} 4 L ${flip>0?-35:-35} 5" stroke="#eef3d2" stroke-width="1.3" opacity=".45" stroke-linecap="round"/>
    </g>
    ${showTag?`<g transform="translate(${flip>0?14:-14},-15) rotate(${flip>0?4:-4})">
      <rect x="-12.5" y="-8" width="25" height="15" rx="3" fill="${J.cream}" stroke="${J.ink}" stroke-width="1.6"/>
      <text x="0" y="2.8" text-anchor="middle" font-family="NotoSC" font-weight="900" font-size="9.4" fill="${J.ink}">${label}</text>
    </g>`:''}
  </g>`;
}
function bananaPeel(t,showTag){
  const x=t.x, y=t.y+2.2*t.s, s=t.s;
  return `<g transform="translate(${x},${y}) scale(${s})">
    <ellipse cx="2" cy="6" rx="22" ry="6" fill="#06130d" opacity=".3" filter="url(#${P}-blur)"/>
    <g filter="url(#${P}-wob2)">
      <path d="M 13 4 Q 22 5 27 0" fill="none" stroke="#6f7b72" stroke-width="2" stroke-dasharray="2.2 1.8" stroke-linecap="round"/>
      <path d="M -24 5 Q -22 -3 -8 -4 L 10 -4 Q 22 -3 24 5 Q 14 10 0 10 Q -14 10 -24 5 Z" fill="#8a968d" stroke="${J.ink}" stroke-width="2" stroke-linejoin="round"/>
      <path d="M -19 4 Q -16 -1 -7 -1 L 9 -1 Q 18 -1 20 4 Q 10 7 0 7 Q -10 7 -19 4 Z" fill="#c6d0c3" opacity=".75"/>
      <path d="M -18 3 Q -24 -4 -24 -13 Q -21 -18 -16 -15 L -5 -5 Q 0 -8 5 -5 L 16 -15 Q 21 -18 24 -13 Q 24 -4 18 3 Q 6 0 0 0 Q -6 0 -18 3 Z" fill="#aab5a9" stroke="${J.ink}" stroke-width="1.9" stroke-linejoin="round"/>
      <path d="M -20 -12 L -18 -8 L -15 -11 Z M -14 -10 L -12 -6 L -9 -8 Z M 20 -12 L 18 -8 L 15 -11 Z M 14 -10 L 12 -6 L 9 -8 Z" fill="#f2e3c0" stroke="${J.ink}" stroke-width=".7" stroke-linejoin="round"/>
      <path d="M -22 -13 Q -19 -16 -16 -13 L -5 -4 Q 0 -7 5 -4 L 16 -13 Q 19 -16 22 -13" fill="none" stroke="${J.ink}" stroke-width="1"/>
      <circle cx="0" cy="3" r="3.2" fill="#c77832" stroke="${J.ink}" stroke-width="1.3"/>
      <path d="M -2 3 H 2" stroke="${J.ink}" stroke-width="1"/>
    </g>
    ${showTag?`<g transform="translate(-16,-19) rotate(-5)"><rect x="-12" y="-7.5" width="24" height="14" rx="3" fill="${J.cream}" stroke="${J.ink}" stroke-width="1.5"/><text x="0" y="2.8" text-anchor="middle" font-family="NotoSC" font-weight="900" font-size="9" fill="${J.ink}">夹住</text></g>`:''}
  </g>`;
}
function cakeFood(t){
  const x=t.x, y=t.y+2.6*t.s, s=t.s;
  return `<g transform="translate(${x},${y}) scale(${s})">
    <ellipse cx="2" cy="8" rx="22" ry="6" fill="#06130d" opacity=".3" filter="url(#${P}-blur)"/>
    <g filter="url(#${P}-wob2)">
      <ellipse cx="0" cy="8" rx="20" ry="5.5" fill="#f2cf7d" opacity=".36" filter="url(#${P}-blur)"/>
      <path d="M -16 -4 Q -17 -18 -7 -22 L 7 -22 Q 17 -18 16 -4 Z" fill="#8f5f35" stroke="${J.ink}" stroke-width="1.8" stroke-linejoin="round"/>
      <path d="M -14 -8 Q -13 -17 -6 -19 L 6 -19 Q 13 -17 14 -8 Z" fill="#b8793f" stroke="${J.ink}" stroke-width="1.1"/>
      <path d="M -12 -2 Q -6 -9 0 -3 Q 6 -9 12 -2 Z" fill="#ffe5a0" opacity=".9"/>
      <rect x="-16" y="-4" width="32" height="14" rx="2.5" fill="#a56934" stroke="${J.ink}" stroke-width="1.9"/>
      <path d="M -16 1 H 16 M -10 -4 V 10 M 10 -4 V 10" fill="none" stroke="#f0c96b" stroke-width="2.2"/>
      <rect x="-4" y="0" width="8" height="7" rx="1.2" fill="#f0c96b" stroke="${J.ink}" stroke-width=".9"/>
      <circle cx="0" cy="3.2" r="1.1" fill="${J.ink}"/>
      <path d="M -16 8 Q 0 12 16 8" fill="none" stroke="${J.ink}" stroke-width="1.2" opacity=".6"/>
      <path d="${starPath(0,-14,4.6)}" fill="#ffe08a" stroke="${J.ink}" stroke-width="1" stroke-linejoin="round"/>
      <path d="${starPath(-22,-18,2.6)}" fill="${J.goldLight}" opacity=".95"/>
      <path d="${starPath(21,-7,2.0)}" fill="${J.goldLight}" opacity=".8"/>
    </g>
  </g>`;
}
function mudPit(t,showTag){
  showTag=showTag!==false;
  const x=t.x, y=t.y+3*t.s, s=t.s;
  return `<g transform="translate(${x},${y}) scale(${s})">
    <ellipse cx="2" cy="3" rx="23" ry="11" fill="#06130d" opacity=".24" filter="url(#${P}-blur)"/>
    <g filter="url(#${P}-wob2)">
      <path d="M -21 0 Q -21 -10 -6 -11 Q 10 -13 20 -5 Q 25 1 18 6 Q 8 12 -8 10 Q -21 8 -21 0 Z" fill="#5d5940" stroke="${J.ink}" stroke-width="2.2" stroke-linejoin="round"/>
      <path d="M -16 0 Q -15 -6 -4 -7 Q 8 -8 15 -3 Q 18 1 13 4 Q 6 8 -6 7 Q -16 5 -16 0 Z" fill="#85784f"/>
      <path d="M -10 1 Q -8 -5 -1 -5 Q 7 -5 9 -1 Q 10 3 4 4 Q -2 5 -5 2 Q -7 0 -3 -1.4" fill="none" stroke="#302b1e" stroke-width="1.8" stroke-linecap="round"/>
      <circle cx="-15" cy="-5" r="2.2" fill="#b0a079" stroke="${J.ink}" stroke-width="1.1"/>
      <circle cx="14" cy="4" r="1.8" fill="#b0a079" stroke="${J.ink}" stroke-width="1"/>
      <path d="M -18 -10 q -2 -4 1 -6 M 4 -12 q 2 -3 0 -5" fill="none" stroke="#8f7d55" stroke-width="1.5" stroke-linecap="round" opacity=".7"/>
    </g>
    ${jGrass(-21,-2,0.5,'#6c9554')}${jGrass(22,-1,0.45,'#6c9554')}
    ${showTag?`<g transform="translate(15,-17) rotate(4)"><rect x="-12" y="-7.5" width="24" height="14" rx="3" fill="${J.cream}" stroke="${J.ink}" stroke-width="1.5"/><text x="0" y="2.8" text-anchor="middle" font-family="NotoSC" font-weight="900" font-size="9" fill="${J.ink}">←-1</text></g>`:''}
  </g>`;
}

/* ---------- 起终点：藤蔓石门 ---------- */
function startGate(t){
  const x=t.x,y=t.y+3*t.s,s=t.s;
  return `<g transform="translate(${x},${y}) scale(${s})">
    <ellipse cx="3" cy="2" rx="26" ry="6" fill="#06130d" opacity=".32" filter="url(#${P}-blur)"/>
    <g filter="url(#${P}-wob2)">
      <path d="M -21 2 Q -24 -12 -21 -32 L -13 -34 Q -9 -14 -11 2 Z" fill="${J.rock}" stroke="${J.ink}" stroke-width="1.8" stroke-linejoin="round"/>
      <path d="M 11 2 Q 9 -14 13 -34 L 21 -32 Q 24 -12 21 2 Z" fill="${J.rock}" stroke="${J.ink}" stroke-width="1.8" stroke-linejoin="round"/>
      <path d="M -20 -8 L -12 -10 M -20 -20 L -12 -22 M 12 -10 L 20 -8 M 12 -22 L 20 -20" fill="none" stroke="${J.rockDark}" stroke-width="1" opacity=".6"/>
      <path d="M -21 -28 Q -18 -35 -13 -31 Q -14 -24 -18 -22 Z" fill="${J.moss}" opacity=".8"/>
      <path d="M 13 -31 Q 18 -35 21 -28 Q 17 -25 14 -24 Z" fill="${J.moss}" opacity=".8"/>
      <path d="M -13 -33 Q 0 -52 13 -33" fill="none" stroke="${J.woodDark}" stroke-width="3.6" stroke-linecap="round"/>
      <path d="M -13 -33 Q 0 -52 13 -33" fill="none" stroke="${J.leafMid}" stroke-width="1.4" stroke-linecap="round" stroke-dasharray="2 3"/>
      <path d="M -2 -42 L -2 -34 M 2 -42 L 2 -34" stroke="${J.woodDark}" stroke-width="1.4"/>
      <rect x="-21" y="-64" width="42" height="20" rx="4" fill="${J.cream}" stroke="${J.ink}" stroke-width="2" transform="rotate(-1.5 0 -54)"/>
      <text x="0" y="-49.4" text-anchor="middle" font-family="STHupo" font-size="13" fill="${J.ink}" transform="rotate(-1.5 0 -54)">起点</text>
      ${jLeaf(-21,-32,10,3,-150,'#3f8a5c',{stroke:J.ink,sw:.7})}
      ${jLeaf(21,-32,10,3,-30,'#3f8a5c',{stroke:J.ink,sw:.7})}
    </g>
  </g>`;
}
function finishGate(t, withSign = true){
  const x=t.x,y=t.y+3*t.s,s=t.s;
  let chk='';
  for(let r=0;r<2;r++) for(let c=0;c<6;c++){
    if((r+c)%2===0) chk+=`<rect x="${-21+c*7}" y="${-42+r*7}" width="7" height="7" fill="${J.leafDark}"/>`;
  }
  return `<g transform="translate(${x},${y}) scale(${s})">
    <ellipse cx="3" cy="2" rx="26" ry="6" fill="#06130d" opacity=".32" filter="url(#${P}-blur)"/>
    <g filter="url(#${P}-wob2)">
      <path d="M -20 2 L -20 -42 M 20 2 L 20 -42" stroke="${J.wood}" stroke-width="6" stroke-linecap="round"/>
      <path d="M -20 2 L -20 -42 M 20 2 L 20 -42" stroke="${J.ink}" stroke-width="1.5" stroke-linecap="round" fill="none" opacity=".5"/>
      <rect x="-21" y="-42" width="42" height="14" fill="${J.cream}" stroke="${J.ink}" stroke-width="1.9"/>
      ${chk}
      ${withSign ? `<path d="M -2 -66 L -2 -42 M 2 -66 L 2 -42" stroke="${J.woodDark}" stroke-width="1.3"/>
      <rect x="-22" y="-68" width="44" height="20" rx="4" fill="${J.cream}" stroke="${J.ink}" stroke-width="2" transform="rotate(1.2 0 -58)"/>
      <text x="0" y="-53.4" text-anchor="middle" font-family="STHupo" font-size="13" fill="${J.ink}" transform="rotate(1.2 0 -58)">终点</text>
      ${jLeaf(-20,-72,12,3.6,-158,'#3f8a5c',{stroke:J.ink,sw:.7})}
      ${jLeaf(20,-72,12,3.6,-22,'#3f8a5c',{stroke:J.ink,sw:.7})}` : ''}
      ${jLeaf(-21,-30,10,3,150,J.leafMid,{stroke:J.ink,sw:.6})}
      ${jLeaf(21,-28,10,3,30,J.leafMid,{stroke:J.ink,sw:.6})}
      <path d="M -24 2 Q -27 -3 -23 -7 M 24 2 Q 27 -3 23 -7" fill="none" stroke="${J.moss}" stroke-width="2" opacity=".7"/>
    </g>
  </g>`;
}

/* ---------- 站台合成（含特殊格、起终点） ---------- */
function stationsSVG(exportMode){
  let out='';
  const ts=exportMode?tilesExact:tiles;
  ts.forEach(t=>{
    const sp=SPECIAL[t.i];
    if(t.i===0) out+=startGate(t);
    else if(sp){
      if(sp.k==='speed') out+=speedPad(t,sp.dir,sp.label,true);
      else if(sp.k==='banana') out+=bananaPeel(t,t.i!==7);
      else if(sp.k==='cake') out+=cakeFood(t);
      else if(sp.k==='mud') out+=mudPit(t,true);
    }
  });
  out+=finishGate(finish);
  ts.forEach(t=>{
    const sp=SPECIAL[t.i];
    if(t.i===0) out+=jNumText(t.x+30*t.s,t.y+18*t.s,0,t.s);
    else if(sp) out+=jNumText(t.x+14*t.s,t.y+22*t.s,t.i,t.s);
    else out+=jNumBadge(t.x,t.y+1.3*t.s,t.i,t.s);
  });
  out+=jNumText(finish.x+18*finish.s,finish.y+18*finish.s,30,finish.s);
  return out;
}

/* ---------- 总装 ---------- */
function buildScene(phase, viewBox){
  const exportMode=phase==='export';
  P='s'+Math.random().toString(36).slice(2,6);
  const defs=defsSVG();
  let body='';
  body+=terrainSVG();
  body+=waterSVG();
  body+=roadSVG(exportMode);
  body+=grassFieldSVG(exportMode);
  body+=propsSVG();
  body+=foregroundSVG();
  body+=paperOverlay();
  body+=`<rect width="375" height="812" fill="url(#${P}-vig)"/>`;
  body+=stationsSVG(exportMode);
  if(!exportMode){
    if(phase&&phase!=='main') body+=hopFx(phase);
    body+=tokensSVG(phase);
  }
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${viewBox||'0 0 375 812'}" preserveAspectRatio="xMidYMid slice">${defs}${body}</svg>`;
}
function propsPlaceholder(){ return ''; }
