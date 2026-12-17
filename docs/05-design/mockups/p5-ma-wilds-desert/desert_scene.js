/* p5 荒野狂野 · 沙漠遗迹版
 * 设计原则（按用户反馈）：
 *  - 赛道、站点、特殊格、起终点坐标保持固定几何（直接调用 track_base.js 的 roadSVG / stationsSVG）；
 *  - 背景自己画，不铺任何 AI 底图，也不画第二条路；
 *  - 遗迹、石头、枯树、仙人掌、秃鹫、狮子等都安排在赛道周围的空档里，画面里只有这一条固定赛道；
 *  - 画风对齐「温和赛道（mild-city）」：奶油纸底、粗墨线、平涂色块、贴纸式硬投影、纸张颗粒。
 */

const DS = {
  ink: '#1e150d', ink2: '#4a3523',
  paper: '#efe3cb', sand: '#ead7b2', sandDark: '#d7b98a', sandDeep: '#bd9863',
  stone: '#d8ba8b', stoneLight: '#efdcb6', stoneShadow: '#b39162', stoneDark: '#8b6d49',
  gold: '#e8b93f', goldDark: '#b68427', rust: '#b3502f', rustLight: '#cd7349',
  teal: '#3f7d7a', blue: '#4a6da8', leaf: '#5d7c45', leafDark: '#455f38', leafLight: '#7c9558',
  cactus: '#6f8a58', cactusDark: '#556e45', cloud: '#f8efe0', cream: '#fbf3e4', shadow: '#1b1209'
};

/* 贴纸式硬投影（不模糊）和纸张网格 */
function dsDefs() {
  return `<defs>
    <filter id="${P}-dShadow" x="-35%" y="-35%" width="180%" height="180%">
      <feDropShadow dx="2.4" dy="3.2" stdDeviation="0" flood-color="${DS.shadow}" flood-opacity=".28"/>
    </filter>
    <pattern id="${P}-dGrid" width="28" height="28" patternUnits="userSpaceOnUse">
      <path d="M 28 0 H 0 V 28" fill="none" stroke="#c9b089" stroke-width=".7" opacity=".45"/>
    </pattern>
    <linearGradient id="${P}-dSky" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#fbf3e2"/><stop offset="1" stop-color="#f1dfbe"/>
    </linearGradient>
    <linearGradient id="${P}-dSand" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#f2e6ce"/><stop offset=".58" stop-color="#ebd8b3"/><stop offset="1" stop-color="#e2c694"/>
    </linearGradient>
    <linearGradient id="${P}-dStone" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#f0dcb7"/><stop offset="1" stop-color="#d0ad79"/>
    </linearGradient>
  </defs>`;
}

function dsCloud(x, y, s) {
  return `<g transform="translate(${x} ${y}) scale(${s})" filter="url(#${P}-dShadow)">
    <path d="M -24 6 Q -30 -1 -19 -4 Q -17 -14 -5 -12 Q 1 -22 13 -14 Q 24 -17 27 -6 Q 35 0 27 6 Z"
      fill="${DS.cloud}" stroke="${DS.ink}" stroke-width="1.8" stroke-linejoin="round"/>
    <path d="M -15 2 Q -4 -2 5 2" fill="none" stroke="${DS.ink}" stroke-width="1" opacity=".22"/>
  </g>`;
}

function dsSun(x, y, r) {
  let s = `<g transform="translate(${x} ${y})" stroke-linecap="round">
    <circle r="${r}" fill="${DS.gold}" stroke="${DS.ink}" stroke-width="1.8"/>`;
  for (let i = 0; i < 8; i++) {
    const a = i * Math.PI / 4 + Math.PI / 8;
    s += `<line x1="${Math.cos(a) * (r + 4)}" y1="${Math.sin(a) * (r + 4)}"
      x2="${Math.cos(a) * (r + 9)}" y2="${Math.sin(a) * (r + 9)}"
      stroke="${DS.goldDark}" stroke-width="1.8"/>`;
  }
  return s + `</g>`;
}

function dsPyramid(x, baseY, w, h, fill, line) {
  return `<g stroke="${line}" stroke-width="1.3" stroke-linejoin="round">
    <path d="M ${x - w / 2} ${baseY} L ${x} ${baseY - h} L ${x + w / 2} ${baseY} Z" fill="${fill}"/>
    <path d="M ${x} ${baseY - h} L ${x + w * .16} ${baseY} L ${x + w / 2} ${baseY} Z" fill="#c8a574" opacity=".55"/>
    <path d="M ${x - w / 2} ${baseY} H ${x + w / 2}" fill="none"/>
  </g>`;
}

function dsMesa(x, baseY, w, h, fill) {
  return `<g stroke="#a9875c" stroke-width="1.3" stroke-linejoin="round">
    <path d="M ${x - w / 2} ${baseY} L ${x - w * .38} ${baseY - h * .72} L ${x - w * .2} ${baseY - h}
      L ${x + w * .22} ${baseY - h} L ${x + w * .4} ${baseY - h * .62} L ${x + w / 2} ${baseY} Z" fill="${fill}"/>
    <path d="M ${x - w * .2} ${baseY - h} L ${x - w * .1} ${baseY - h * .55}
      M ${x + w * .08} ${baseY - h} L ${x + w * .14} ${baseY - h * .4}" fill="none" stroke="#b99a6e" opacity=".65"/>
  </g>`;
}

function dsDune(cx, baseY, w, h, fill, stroke, sw, opacity) {
  const l = cx - w / 2, r = cx + w / 2;
  const d = `M ${l} ${baseY} C ${l + w * .16} ${baseY - h * .95}, ${l + w * .34} ${baseY - h * 1.1},
    ${l + w * .56} ${baseY - h * .46} C ${l + w * .72} ${baseY - h * .08},
    ${r - w * .1} ${baseY - h * .18}, ${r} ${baseY} Z`;
  return `<path d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${sw || 1.2}" opacity="${opacity || 1}" stroke-linejoin="round"/>`;
}

function dsGroundTexture() {
  const r = mulberry32(7421);
  let s = '';
  for (let i = 0; i < 95; i++) {
    const x = 5 + r() * 365, y = 152 + r() * 652, rr = .5 + r() * 1.05;
    s += `<ellipse cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" rx="${rr.toFixed(1)}" ry="${(rr * .55).toFixed(1)}"
      fill="#ab875a" opacity="${(.28 + r() * .16).toFixed(2)}"/>`;
  }
  for (let i = 0; i < 15; i++) {
    const x = 12 + r() * 350, y = 165 + r() * 610, a = r() * 6.28, len = 6 + r() * 12;
    s += `<path d="M ${x.toFixed(1)} ${y.toFixed(1)} l ${(Math.cos(a) * len * .5).toFixed(1)} ${(Math.sin(a) * len * .3).toFixed(1)}
      l ${(Math.cos(a + 1) * len * .45).toFixed(1)} ${(Math.sin(a + 1) * len * .3).toFixed(1)}"
      fill="none" stroke="#a37f54" stroke-width=".9" opacity=".36" stroke-linecap="round"/>`;
  }
  return s;
}

function dsRock(cx, baseY, s, fill) {
  const c = fill || DS.stone;
  return `<g transform="translate(${cx} ${baseY}) scale(${s})" filter="url(#${P}-dShadow)">
    <path d="M -21 0 L -18 -11 L -8 -19 L 2 -16 L 11 -21 L 20 -11 L 24 0 Z"
      fill="${c}" stroke="${DS.ink}" stroke-width="2" stroke-linejoin="round"/>
    <path d="M -8 -18 L -3 -9 L 5 -12 L 11 -20 M 5 -12 L 8 -2" fill="none"
      stroke="${DS.stoneLight}" stroke-width="2" opacity=".72" stroke-linejoin="round"/>
    <path d="M -15 -4 Q -4 -7 6 -4" fill="none" stroke="${DS.ink}" stroke-width="1" opacity=".25"/>
  </g>`;
}

function dsCrack(x, y, sx, sy) {
  return `<path d="M ${x} ${y} l ${-2 * sx} ${5 * sy} l ${4 * sx} ${4 * sy} l ${-2 * sx} ${6 * sy}"
    fill="none" stroke="${DS.ink}" stroke-width="1.1" opacity=".5" stroke-linecap="round" stroke-linejoin="round"/>`;
}

/* 沙岩小建筑 / 神庙残迹 */
function dsShrine(x, baseY, w, h) {
  const doorW = w * .28, doorX = w * .36;
  return `<g transform="translate(${x} ${baseY})" filter="url(#${P}-dShadow)">
    <rect x="-4" y="-7" width="${w + 8}" height="7" fill="${DS.stoneDark}" stroke="${DS.ink}" stroke-width="1.8"/>
    <rect x="0" y="${-h + 12}" width="${w}" height="${h - 19}" fill="url(#${P}-dStone)" stroke="${DS.ink}" stroke-width="2"/>
    <rect x="${w * .78}" y="${-h + 12}" width="${w * .22}" height="${h - 19}" fill="${DS.stoneShadow}" opacity=".35"/>
    <rect x="-3" y="${-h + 9}" width="${w + 6}" height="9" fill="${DS.teal}" stroke="${DS.ink}" stroke-width="2"/>
    <path d="M 0 ${-h + 13.5} H ${w}" fill="none" stroke="${DS.gold}" stroke-width="1.2" opacity=".85"/>
    <path d="M 2 ${-h + 28} H ${w - 2}" fill="none" stroke="${DS.stoneDark}" stroke-width="1.2" opacity=".55"/>
    <path d="M ${doorX} 0 L ${doorX} ${-h * .44} Q ${w * .5} ${-h * .58} ${doorX + doorW} ${-h * .44} L ${doorX + doorW} 0 Z"
      fill="#4e3824" stroke="${DS.ink}" stroke-width="1.8" stroke-linejoin="round"/>
    <path d="M ${doorX + 3} ${-h * .42} Q ${w * .5} ${-h * .51} ${doorX + doorW - 3} ${-h * .42}"
      fill="none" stroke="${DS.gold}" stroke-width="1.4" opacity=".75"/>
    <rect x="5" y="${-h + 15}" width="5" height="${h - 24}" fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="1.3"/>
    <rect x="${w - 10}" y="${-h + 15}" width="5" height="${h - 24}" fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="1.3"/>
    ${[.24, .34, .44, .54, .64].map(t => `<rect x="${w * t - 1.3}" y="${-h + 33}" width="2.6" height="2.6"
      fill="${DS.gold}" stroke="${DS.ink}" stroke-width=".6"/>`).join('')}
    ${dsCrack(w * .2, -h + 36, 1, 1)}
    <path d="M ${w * .7} ${-h + 9} l -3 5 l 4 3" fill="none" stroke="${DS.ink}" stroke-width="1.1" opacity=".5"/>
  </g>`;
}

function dsPylon(x, baseY, w, h) {
  const gateL = w * .34, gateR = w * .66;
  return `<g transform="translate(${x} ${baseY})" filter="url(#${P}-dShadow)">
    <path d="M 0 0 L ${w * .04} ${-h + 10} L ${w * .33} ${-h + 10} L ${w * .33} ${-h * .5}
      L ${w * .67} ${-h * .5} L ${w * .67} ${-h + 10} L ${w * .96} ${-h + 10} L ${w} 0 Z"
      fill="url(#${P}-dStone)" stroke="${DS.ink}" stroke-width="2.2" stroke-linejoin="round"/>
    <path d="M ${w * .67} ${-h + 10} L ${w * .96} ${-h + 10} L ${w} 0 L ${w * .67} 0 Z"
      fill="${DS.stoneShadow}" opacity=".3"/>
    <path d="M ${gateL} 0 L ${gateL} ${-h * .42} Q ${w * .5} ${-h * .6} ${gateR} ${-h * .42} L ${gateR} 0 Z"
      fill="#4e3824" stroke="${DS.ink}" stroke-width="1.9" stroke-linejoin="round"/>
    <path d="M 0 ${-h + 10} L ${w * .33} ${-h + 10} M ${w * .67} ${-h + 10} L ${w} ${-h + 10}"
      fill="none" stroke="${DS.teal}" stroke-width="5" opacity=".8"/>
    <path d="M ${w * .05} ${-h + 18} H ${w * .32} M ${w * .68} ${-h + 18} H ${w * .95}"
      fill="none" stroke="${DS.stoneDark}" stroke-width="1.4" opacity=".6"/>
    <path d="M ${w * .11} ${-h + 12} L ${w * .11} ${-h * .52} M ${w * .89} ${-h + 12} L ${w * .89} ${-h * .52}"
      fill="none" stroke="${DS.ink}" stroke-width="1.1" opacity=".3"/>
    ${[-.3, -.14].map(t => `<rect x="${w * .2 - 1.5}" y="${-h + 25}" width="3" height="3" fill="${DS.gold}" stroke="${DS.ink}" stroke-width=".6"/>
      <rect x="${w * .76 - 1.5}" y="${-h + 25}" width="3" height="3" fill="${DS.gold}" stroke="${DS.ink}" stroke-width=".6"/>`).join('')}
    ${dsCrack(w * .22, -h + 32, 1, 1)}
  </g>`;
}

function dsArch(x, baseY, w, h) {
  const d = `M 0 0 L 0 ${-h + 10} Q 0 ${-h} 12 ${-h} L ${w - 12} ${-h} Q ${w} ${-h} ${w} ${-h + 10}
    L ${w} 0 L ${w * .68} 0 L ${w * .68} ${-h * .46} Q ${w * .68} ${-h * .7} ${w * .5} ${-h * .7}
    Q ${w * .32} ${-h * .7} ${w * .32} ${-h * .46} L ${w * .32} 0 Z`;
  let s = `<g transform="translate(${x} ${baseY})" filter="url(#${P}-dShadow)">
    <path d="${d}" fill="url(#${P}-dStone)" stroke="${DS.ink}" stroke-width="2.2" stroke-linejoin="round"/>
    <path d="M ${w * .68} 0 L ${w * .68} ${-h * .46} Q ${w * .68} ${-h * .7} ${w * .5} ${-h * .7}
      Q ${w * .32} ${-h * .7} ${w * .32} ${-h * .46} L ${w * .32} 0"
      fill="none" stroke="${DS.ink}" stroke-width="1.8" opacity=".85"/>
    <rect x="13" y="${-h + 5}" width="${w - 26}" height="6" fill="${DS.teal}" stroke="${DS.ink}" stroke-width="1.4"/>
    <path d="M 3 ${-h + 23} H ${w - 3}" fill="none" stroke="${DS.stoneDark}" stroke-width="1.2" opacity=".55"/>`;
  for (let i = 1; i <= 3; i++) {
    const yy = -h * .16 * i;
    s += `<path d="M 1 ${yy} H ${w * .31} M ${w * .69} ${yy} H ${w - 1}" fill="none"
      stroke="${DS.ink}" stroke-width=".9" opacity=".3"/>`;
  }
  s += `<path d="M ${w * .5} ${-h * .7} L ${w * .5} ${-h} M ${w * .41} ${-h * .67} L ${w * .35} ${-h}
    M ${w * .59} ${-h * .67} L ${w * .65} ${-h}" fill="none" stroke="${DS.ink}" stroke-width="1" opacity=".35"/>
    <path d="M 6 ${-h + 23} q 4 5 0 10" fill="none" stroke="${DS.ink}" stroke-width="1" opacity=".45"/>
  </g>`;
  return s;
}

function dsPortico(x, baseY, w, h) {
  const colW = 8, xs = [7, w * .32, w * .58, w - 15];
  let s = `<g transform="translate(${x} ${baseY})" filter="url(#${P}-dShadow)">
    <rect x="-4" y="-8" width="${w + 8}" height="8" fill="${DS.stoneDark}" stroke="${DS.ink}" stroke-width="1.8"/>
    <rect x="2" y="${-h + 25}" width="${w - 4}" height="${h - 33}" fill="${DS.stone}" stroke="${DS.ink}" stroke-width="1.8"/>
    <rect x="0" y="${-h + 19}" width="${w}" height="8" fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="2"/>
    <path d="M 0 ${-h + 19} L ${w * .5} ${-h + 5} L ${w} ${-h + 19} Z" fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="2" stroke-linejoin="round"/>
    <path d="M ${w * .20} ${-h + 17} L ${w * .5} ${-h + 9} L ${w * .80} ${-h + 17} Z" fill="${DS.rustLight}" stroke="${DS.ink}" stroke-width="1.2"/>
    <path d="M ${w * .18} ${-h + 16} L ${w * .5} ${-h + 8} L ${w * .82} ${-h + 16}" fill="none" stroke="${DS.gold}" stroke-width="1.3" opacity=".8"/>
    <path d="M ${w * .38} 0 L ${w * .38} ${-h * .36} Q ${w * .5} ${-h * .48} ${w * .62} ${-h * .36} L ${w * .62} 0 Z"
      fill="#4d3722" stroke="${DS.ink}" stroke-width="1.7" stroke-linejoin="round"/>`;
  xs.forEach((cx, i) => {
    const top = -h + 27, bottom = -8, broken = i === 3;
    const t = broken ? top + 9 : top;
    if (!broken) s += `<rect x="${cx - 1.5}" y="${top - 4}" width="${colW + 3}" height="5" fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="1.5"/>`;
    s += `<rect x="${cx}" y="${t}" width="${colW}" height="${bottom - t}" fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="1.7"/>`;
    s += `<path d="M ${cx + 2.6} ${t + 2} V ${bottom - 2} M ${cx + 5.4} ${t + 2} V ${bottom - 2}" fill="none" stroke="${DS.stoneDark}" stroke-width=".9" opacity=".55"/>`;
    if (broken) s += `<path d="M ${cx} ${t} l 2 -4 l 2 4 l 2 -5 l 2 5" fill="none" stroke="${DS.ink}" stroke-width="1.5" stroke-linejoin="round"/>`;
  });
  s += `<rect x="${w * .46}" y="${-h + 38}" width="3" height="3" fill="${DS.gold}" stroke="${DS.ink}" stroke-width=".6"/>
    <rect x="${w * .54}" y="${-h + 38}" width="3" height="3" fill="${DS.gold}" stroke="${DS.ink}" stroke-width=".6"/>
    ${dsCrack(w * .12, -h + 36, 1, 1)}
  </g>`;
  return s;
}

function dsObelisk(cx, baseY, h, tilt) {
  const g = `<g transform="rotate(${tilt || 0})" filter="url(#${P}-dShadow)">
    <rect x="-10" y="-8" width="20" height="8" fill="${DS.stoneDark}" stroke="${DS.ink}" stroke-width="1.7"/>
    <path d="M -5 -8 L -3.4 ${-h + 9} L 3.4 ${-h + 9} L 5 -8 Z" fill="url(#${P}-dStone)" stroke="${DS.ink}" stroke-width="2" stroke-linejoin="round"/>
    <path d="M -2.6 ${-h + 9} L 0 ${-h} L 2.6 ${-h + 9} Z" fill="${DS.gold}" stroke="${DS.ink}" stroke-width="1.3" stroke-linejoin="round"/>
    ${[.24, .38, .52, .66].map(t => `<rect x="-1.4" y="${-h * t}" width="2.8" height="2.8" fill="none" stroke="${DS.ink}" stroke-width=".8" opacity=".55" transform="rotate(45 0 ${-h * t + 1.4})"/>`).join('')}
    <path d="M 2.2 -14 V ${-h + 12}" fill="none" stroke="${DS.stoneLight}" stroke-width="1" opacity=".7"/>
  </g>`;
  return `<g transform="translate(${cx} ${baseY})">${g}</g>`;
}

function dsColumn(cx, baseY, h, w, broken) {
  let s = `<rect x="${cx - w / 2 - 2}" y="-6" width="${w + 4}" height="6" fill="${DS.stoneDark}" stroke="${DS.ink}" stroke-width="1.5"/>`;
  const top = -6 - h;
  if (!broken) {
    s += `<rect x="${cx - w / 2 - 2}" y="${top - 5}" width="${w + 4}" height="5" fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="1.6"/>`;
    s += `<rect x="${cx - w / 2}" y="${top}" width="${w}" height="${h}" fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="1.8"/>`;
  } else {
    s += `<path d="M ${cx - w / 2} ${top + 6} l ${w * .25} -6 l ${w * .25} 6 l ${w * .25} -4 l ${w * .25} 4 L ${cx + w / 2} -6 L ${cx - w / 2} -6 Z"
      fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="1.8" stroke-linejoin="round"/>`;
  }
  s += `<path d="M ${cx - w * .16} ${top + 8} V -10 M ${cx + w * .16} ${top + 8} V -10" fill="none"
    stroke="${DS.stoneDark}" stroke-width="1" opacity=".55"/>`;
  return s;
}

function dsColumns(x, baseY, w, h) {
  let s = `<g transform="translate(${x} 0)" filter="url(#${P}-dShadow)">`;
  s += dsColumn(w * .2, baseY, h * .72, 9, false);
  s += dsColumn(w * .55, baseY, h * .95, 10, true);
  s += dsColumn(w * .86, baseY, h * .5, 9, true);
  s += `<g transform="translate(${w * .72} ${baseY - 5}) rotate(-12)">
    <rect x="-10" y="-8" width="20" height="8" fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="1.7"/>
    <path d="M -6 -8 V -1 M -1 -8 V -1 M 4 -8 V -1" fill="none" stroke="${DS.stoneDark}" stroke-width=".9" opacity=".6"/>
  </g>`;
  s += `<ellipse cx="${w * .55}" cy="${baseY - 2}" rx="12" ry="3" fill="${DS.shadow}" opacity=".18"/>`;
  s += `</g>`;
  return s;
}

function dsPalm(cx, baseY, s, alive, lean) {
  const lx = lean || 0, trunkH = 90;
  let g = `<ellipse cx="0" cy="0" rx="19" ry="4" fill="${DS.shadow}" opacity=".16"/>
    <path d="M -20 0 Q 0 5 20 0 L 14 -4 L -14 -4 Z" fill="${DS.sandDark}" stroke="${DS.ink}" stroke-width="1.2"/>`;
  const d = `M 0 -2 Q ${-6 + lx * .4} ${-trunkH * .5} ${lx} ${-trunkH + 6}`;
  g += `<path d="${d}" fill="none" stroke="${DS.ink}" stroke-width="10" stroke-linecap="round"/>`;
  g += `<path d="${d}" fill="none" stroke="${alive ? '#b08254' : '#a47a4d'}" stroke-width="6.5" stroke-linecap="round"/>`;
  for (let i = 1; i < 8; i++) {
    const t = i / 8, px = 2 * (1 - t) * t * (-6 + lx * .4) + t * t * lx;
    const py = (1 - t) * (1 - t) * (-2) + 2 * (1 - t) * t * (-trunkH * .5) + t * t * (-trunkH + 6);
    g += `<path d="M ${px - 4} ${py} Q ${px} ${py + 1.4} ${px + 4} ${py}" fill="none" stroke="${DS.ink}" stroke-width="1" opacity=".55"/>`;
  }
  const cX = lx, cY = -trunkH + 4;
  const angles = alive ? [-150, -112, -75, -38, 0, 38, 75, 112, 150] : [80, 100, 120, 140, 160];
  const cols = alive ? [DS.leaf, DS.leafDark, DS.leafLight] : ['#b48d5e', '#9e784e', '#c19a68'];
  angles.forEach((a, i) => {
    const len = alive ? (i % 2 ? 30 : 35) : (i % 2 ? 24 : 29);
    g += `<g transform="translate(${cX} ${cY}) rotate(${a}) scale(${len / 34})">
      <path d="M 0 0 Q 14 -10 34 -4 Q 26 4 16 3 Q 7 4 0 0 Z" fill="${cols[i % cols.length]}"
        stroke="${DS.ink}" stroke-width="1.5" stroke-linejoin="round"/>
      <path d="M 4 -1 Q 16 -5 28 -3" fill="none" stroke="${DS.ink}" stroke-width=".8" opacity=".32"/>
    </g>`;
  });
  if (alive) {
    g += `<circle cx="${cX + 4}" cy="${cY + 4}" r="2.2" fill="${DS.rust}" stroke="${DS.ink}" stroke-width=".8"/>
      <circle cx="${cX - 4}" cy="${cY + 3}" r="1.9" fill="${DS.gold}" stroke="${DS.ink}" stroke-width=".8"/>
      <circle cx="${cX + 1}" cy="${cY - 1}" r="1.6" fill="${DS.rust}" stroke="${DS.ink}" stroke-width=".7"/>`;
  } else {
    g += `<circle cx="${cX}" cy="${cY}" r="3" fill="${DS.stoneDark}" stroke="${DS.ink}" stroke-width="1.2"/>`;
  }
  return `<g transform="translate(${cx} ${baseY}) scale(${s})" filter="url(#${P}-dShadow)">${g}</g>`;
}

function dsCactus(cx, baseY, s) {
  const g = `<ellipse cx="0" cy="0" rx="15" ry="3" fill="${DS.shadow}" opacity=".16"/>
    <g fill="none" stroke-linecap="round">
      <path d="M -2 -22 Q -17 -22 -17 -36 L -17 -42 M 2 -30 Q 16 -30 16 -44" stroke="${DS.ink}" stroke-width="10"/>
      <path d="M 0 -44 L 0 0" stroke="${DS.ink}" stroke-width="14"/>
      <path d="M -2 -22 Q -17 -22 -17 -36 L -17 -42 M 2 -30 Q 16 -30 16 -44" stroke="${DS.cactus}" stroke-width="5.6"/>
      <path d="M 0 -44 L 0 0" stroke="${DS.cactus}" stroke-width="9.5"/>
    </g>
    <path d="M -3.4 -40 V -6 M 3.4 -40 V -6 M -17 -38 V -26 M 16 -42 V -31" fill="none"
      stroke="${DS.cactusDark}" stroke-width="1.1" opacity=".8" stroke-linecap="round"/>
    <circle cx="0" cy="-44" r="2.6" fill="${DS.gold}" stroke="${DS.ink}" stroke-width=".9"/>
    <circle cx="-17" cy="-42" r="2" fill="${DS.rustLight}" stroke="${DS.ink}" stroke-width=".8"/>
    <path d="M 0 -15 l 2 2 M 2 -8 l -2 2 M -2 -28 l 2 2" fill="none" stroke="${DS.ink}" stroke-width=".9" opacity=".55"/>`;
  return `<g transform="translate(${cx} ${baseY}) scale(${s})" filter="url(#${P}-dShadow)">${g}</g>`;
}

function dsDeadTree(cx, baseY, s) {
  const paths = [
    `M 0 0 C -5 -16 -4 -30 2 -46`,
    `M 1 -27 Q 12 -35 19 -49 Q 23 -57 30 -62`,
    `M 0 -38 Q -11 -47 -15 -61 Q -18 -69 -25 -73`,
    `M 19 -49 Q 29 -50 37 -45`,
    `M -15 -61 Q -23 -62 -30 -57`,
    `M 2 -46 Q 7 -55 6 -64`
  ];
  let g = `<ellipse cx="0" cy="0" rx="20" ry="4" fill="${DS.shadow}" opacity=".16"/>`;
  paths.forEach(p => {
    g += `<path d="${p}" fill="none" stroke="${DS.ink}" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>`;
  });
  paths.forEach(p => {
    g += `<path d="${p}" fill="none" stroke="#967350" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round"/>`;
  });
  g += `<path d="M 2 -30 l 4 3 l -2 4" fill="none" stroke="${DS.ink}" stroke-width="1" opacity=".5"/>
    <path d="M -4 -10 q 4 -3 8 0" fill="none" stroke="${DS.ink}" stroke-width="1" opacity=".4"/>`;
  return `<g transform="translate(${cx} ${baseY}) scale(${s})" filter="url(#${P}-dShadow)">${g}</g>`;
}

function dsShrub(cx, baseY, s) {
  const g = `<ellipse cx="0" cy="0" rx="14" ry="2.6" fill="${DS.shadow}" opacity=".15"/>
    <g fill="none" stroke-linecap="round">
      <path d="M 0 0 Q -2 -8 -8 -13 M 0 0 Q 1 -9 0 -17 M 0 0 Q 4 -8 10 -14 M -3 -6 Q -9 -8 -12 -10 M 3 -5 Q 9 -7 13 -8"
        stroke="${DS.ink}" stroke-width="3.2"/>
      <path d="M 0 0 Q -2 -8 -8 -13 M 0 0 Q 1 -9 0 -17 M 0 0 Q 4 -8 10 -14 M -3 -6 Q -9 -8 -12 -10 M 3 -5 Q 9 -7 13 -8"
        stroke="#8c714c" stroke-width="1.5"/>
    </g>
    <g fill="${DS.cactus}">
      <ellipse cx="-8" cy="-13" rx="2.6" ry="1.5" transform="rotate(-35 -8 -13)"/>
      <ellipse cx="0" cy="-18" rx="2.7" ry="1.6" transform="rotate(10 0 -18)"/>
      <ellipse cx="10" cy="-14" rx="2.8" ry="1.5" transform="rotate(35 10 -14)"/>
      <ellipse cx="-12" cy="-10" rx="2.4" ry="1.4" transform="rotate(-45 -12 -10)"/>
      <ellipse cx="13" cy="-8" rx="2.4" ry="1.3" transform="rotate(15 13 -8)"/>
    </g>`;
  return `<g transform="translate(${cx} ${baseY}) scale(${s})" filter="url(#${P}-dShadow)">${g}</g>`;
}

function dsVulture(x, y, s, flip) {
  const g = `<g>
    <path d="M -4 -12 L 3 -12" fill="none" stroke="${DS.ink}" stroke-width="1.6"/>
    <path d="M -2 -12 L -3 -1 M 1 -12 L 2 -1 M -4 -1 H -1 M 1 -1 H 4" fill="none" stroke="${DS.ink}" stroke-width="1.7" stroke-linecap="round"/>
    <path d="M -12 -20 L -17 -14 L -11 -11 Z" fill="#403329" stroke="${DS.ink}" stroke-width="1.2" stroke-linejoin="round"/>
    <ellipse cx="-3" cy="-23" rx="9" ry="12" fill="#5a4637" stroke="${DS.ink}" stroke-width="1.8"/>
    <path d="M -6 -28 Q 2 -27 4 -20 Q -2 -15 -9 -18 Z" fill="#403329" stroke="${DS.ink}" stroke-width="1.2" stroke-linejoin="round"/>
    <path d="M 4 -28 Q 10 -33 8 -27 Q 12 -26 10 -23 Q 6 -23 4 -25 Z" fill="${DS.leaf}" stroke="${DS.ink}" stroke-width="1.3" stroke-linejoin="round"/>
    <path d="M 1 -27 Q 6 -36 12 -33 Q 10 -28 5 -27 Z" fill="${DS.cream}" stroke="${DS.ink}" stroke-width="1.1"/>
    <path d="M 9 -37 Q 17 -41 22 -36 L 25 -32 L 20 -31 Q 14 -31 10 -33 Z" fill="#d9b3a6" stroke="${DS.ink}" stroke-width="1.4" stroke-linejoin="round"/>
    <path d="M 21 -35 L 27 -32 L 21 -30 Z" fill="${DS.gold}" stroke="${DS.ink}" stroke-width="1.1" stroke-linejoin="round"/>
    <circle cx="17" cy="-36" r="1.1" fill="${DS.ink}"/>
    <path d="M -8 -24 Q -11 -20 -9 -15" fill="none" stroke="${DS.ink}" stroke-width="1" opacity=".6"/>
  </g>`;
  return `<g transform="translate(${x} ${y}) scale(${(flip ? -1 : 1) * s} ${s})">${g}</g>`;
}

function dsBust(cx, baseY, s, opts) {
  opts = opts || {};
  let g = `<path d="M -30 0 L -27 -7 L 27 -7 L 30 0 Z" fill="${DS.stoneDark}" stroke="${DS.ink}" stroke-width="1.6" stroke-linejoin="round"/>
    <path d="M -23 -7 L -24 -18 Q -12 -23 0 -23 Q 12 -23 24 -18 L 23 -7 Z" fill="${DS.stone}" stroke="${DS.ink}" stroke-width="2" stroke-linejoin="round"/>
    <path d="M -15 -20 Q 0 -14 15 -20" fill="none" stroke="${DS.gold}" stroke-width="1.6" opacity=".85"/>
    <path d="M -12 -15 Q 0 -9 12 -15" fill="none" stroke="${DS.stoneLight}" stroke-width="1.4"/>
    <path d="M -27 -18 C -33 -39 -26 -64 -10 -71 L 10 -71 C 26 -64 33 -39 27 -18 L 15 -17 L 15 -25 Q 0 -20 -15 -25 L -15 -17 Z"
      fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="2.1" stroke-linejoin="round"/>
    <path d="M -27 -18 L -24 -11 L -16 -12 L -15 -20 M 27 -18 L 24 -11 L 16 -12 L 15 -20"
      fill="${DS.stone}" stroke="${DS.ink}" stroke-width="1.6" stroke-linejoin="round"/>
    <g fill="none" stroke="${DS.gold}" stroke-width="1.6" opacity=".8">
      <path d="M -20 -66 C -24 -50 -24 -34 -20 -21"/>
      <path d="M -12 -67 C -15 -50 -15 -34 -12 -22"/>
      <path d="M 20 -66 C 24 -50 24 -34 20 -21"/>
      <path d="M 12 -67 C 15 -50 15 -34 12 -22"/>
    </g>
    <path d="M -16 -63 Q 0 -69 16 -63 L 14 -58 Q 0 -63 -14 -58 Z" fill="${DS.gold}" stroke="${DS.ink}" stroke-width="1.3"/>
    <path d="M -12 -57 Q 0 -61 12 -57 L 13 -34 Q 9 -25 0 -23 Q -9 -25 -13 -34 Z"
      fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="1.7" stroke-linejoin="round"/>
    <g fill="${DS.ink}">
      <ellipse cx="-5.5" cy="-45" rx="2" ry="1.1" transform="rotate(-5 -5.5 -45)"/>
      <ellipse cx="5.5" cy="-45" rx="2" ry="1.1" transform="rotate(5 5.5 -45)"/>
    </g>
    <path d="M -8.5 -49 Q -5.5 -51 -2.5 -49 M 2.5 -49 Q 5.5 -51 8.5 -49"
      fill="none" stroke="${DS.ink}" stroke-width="1.1"/>`;
  if (opts.nose === false) {
    g += `<path d="M -1.6 -46 L 1.5 -46 L .2 -41 Z" fill="${DS.stoneDark}" stroke="${DS.ink}" stroke-width="1" stroke-linejoin="round"/>`;
  } else {
    g += `<path d="M -1.6 -46 L 1.6 -46 L 2.2 -38 L -2.2 -38 Z" fill="${DS.stoneDark}" stroke="${DS.ink}" stroke-width="1.1" stroke-linejoin="round"/>`;
  }
  g += `<path d="M -5 -32 Q 0 -30 5 -32" fill="none" stroke="${DS.ink}" stroke-width="1.4" stroke-linecap="round"/>
    <path d="M -3.5 -25 L -3 -13 L 3 -13 L 3.5 -25 Z" fill="${DS.stone}" stroke="${DS.ink}" stroke-width="1.4" stroke-linejoin="round"/>
    <path d="M -3 -18 H 3 M -2.6 -15 H 2.6" stroke="${DS.ink}" stroke-width=".8" opacity=".5"/>`;
  if (opts.crack !== false) g += `<path d="M -8 -67 L -5 -58 L -7 -51" fill="none" stroke="${DS.ink}" stroke-width="1" opacity=".55"/>`;
  return `<ellipse cx="${cx}" cy="${baseY - 1}" rx="${27 * s}" ry="${4.2 * s}" fill="${DS.shadow}" opacity=".18"/>
    <g transform="translate(${cx} ${baseY}) scale(${s})" filter="url(#${P}-dShadow)">${g}</g>`;
}

/* 沙海金字塔要塞：中央金字塔 + 双塔门楼 + 阶梯（不画人物面孔） */
function dsFortress(cx, baseY, s) {
  const stone = DS.stone, light = DS.stoneLight, shadow = DS.stoneShadow, dark = DS.stoneDark;
  let g = `<ellipse cx="0" cy="2" rx="108" ry="12" fill="${DS.shadow}" opacity=".16"/>`;

  // 后方大金字塔（顶点 y=-166，底宽 184）
  g += `<g filter="url(#${P}-dShadow)">
    <path d="M -92 -16 L 0 -166 L 92 -16 Z" fill="url(#${P}-dStone)" stroke="${DS.ink}" stroke-width="2.4" stroke-linejoin="round"/>
    <path d="M 0 -166 L 92 -16 L 26 -16 Z" fill="${shadow}" opacity=".42"/>
    <path d="M 0 -166 L 0 -16" fill="none" stroke="${DS.ink}" stroke-width="1" opacity=".22"/>
    <path d="M 0 -166 L -16 -140 L 16 -140 Z" fill="${DS.gold}" stroke="${DS.ink}" stroke-width="1.7" stroke-linejoin="round"/>
    <path d="M 0 -166 L 0 -140" fill="none" stroke="${DS.cream}" stroke-width="1" opacity=".65"/>`;
  for (let i = 1; i <= 5; i++) {
    const t = i / 6, y = -166 + 150 * t, hw = 92 * t;
    g += `<path d="M ${-hw.toFixed(1)} ${y.toFixed(1)} H ${hw.toFixed(1)}" fill="none" stroke="${dark}" stroke-width=".9" opacity=".34"/>`;
    if (i < 5) {
      const t2 = (i + 1) / 6, y2 = -166 + 150 * t2, hw2 = 92 * t2;
      for (const k of [-.55, .05, .58]) {
        g += `<path d="M ${(hw * k).toFixed(1)} ${y.toFixed(1)} L ${(hw2 * k * .98).toFixed(1)} ${y2.toFixed(1)}" fill="none" stroke="${dark}" stroke-width=".8" opacity=".28"/>`;
      }
    }
  }
  // 塔面正中的带翼日轮浮雕
  g += `<g opacity=".9">
    <circle cx="0" cy="-92" r="4.3" fill="${DS.gold}" stroke="${DS.ink}" stroke-width="1.1"/>
    <path d="M -4 -92 Q -18 -99 -34 -94 Q -26 -91 -20 -90 Q -28 -87 -36 -87 Q -20 -84 -5 -88 Z" fill="${DS.teal}" stroke="${DS.ink}" stroke-width="1" stroke-linejoin="round"/>
    <path d="M 4 -92 Q 18 -99 34 -94 Q 26 -91 20 -90 Q 28 -87 36 -87 Q 20 -84 5 -88 Z" fill="${DS.teal}" stroke="${DS.ink}" stroke-width="1" stroke-linejoin="round"/>
    <path d="M -30 -91 L -8 -92 M 30 -91 L 8 -92" fill="none" stroke="${DS.gold}" stroke-width="1.1" opacity=".8"/>
  </g></g>`;

  // 城墙（带垛口）
  let wall = `M -100 -16 L -100 -74 `;
  for (let i = 0; i < 7; i++) {
    const x = -100 + i * 28;
    wall += `L ${x} -74 L ${x} -86 L ${x + 14} -86 L ${x + 14} -74 `;
  }
  wall += `L 100 -74 L 100 -16 Z`;
  g += `<g filter="url(#${P}-dShadow)">
    <path d="${wall}" fill="url(#${P}-dStone)" stroke="${DS.ink}" stroke-width="2.2" stroke-linejoin="round"/>
    <rect x="30" y="-74" width="69" height="58" fill="${shadow}" opacity=".22"/>
    <path d="M -96 -62 H 96 M -96 -50 H 96 M -96 -38 H 96 M -96 -26 H 96" fill="none" stroke="${dark}" stroke-width=".8" opacity=".28"/>`;
  for (let i = 0; i < 8; i++) {
    const x = -88 + i * 24, y = i % 2 ? -62 : -50;
    g += `<path d="M ${x} ${y} v 12" fill="none" stroke="${dark}" stroke-width=".8" opacity=".26"/>`;
  }
  g += `</g>`;

  // 两侧高塔 + 旗帜
  for (const side of [-1, 1]) {
    const id = `${P}-tw${side < 0 ? 'L' : 'R'}`;
    const towerD = `M -104 -16 L -98 -108 L -98 -120 L -88 -120 L -88 -108 L -86 -108 L -86 -120 L -76 -120 L -76 -108 L -74 -108 L -74 -120 L -64 -120 L -64 -108 L -60 -108 L -54 -16 Z`;
    g += `<g filter="url(#${P}-dShadow)" transform="scale(${side} 1)">
      <clipPath id="${id}"><path d="${towerD}"/></clipPath>
      <path d="${towerD}" fill="url(#${P}-dStone)" stroke="${DS.ink}" stroke-width="2.2" stroke-linejoin="round"/>
      <path d="M -80 -108 L -64 -108 L -57 -18 L -54 -16 Z" fill="${shadow}" opacity=".3"/>
      <g clip-path="url(#${id})">
        <rect x="-110" y="-93" width="64" height="7" fill="${DS.teal}" opacity=".92"/>
        <path d="M -110 -86 H -50" fill="none" stroke="${DS.gold}" stroke-width="1.3" opacity=".9"/>
        <path d="M -110 -74 H -50 M -110 -54 H -50 M -110 -34 H -50" fill="none" stroke="${dark}" stroke-width=".8" opacity=".3"/>
        <path d="M -95 -104 V -16 M -83 -104 V -16 M -71 -104 V -16" fill="none" stroke="${dark}" stroke-width=".7" opacity=".22"/>
      </g>
      <rect x="-81" y="-40" width="3" height="13" rx="1.4" fill="#3d2b1a" opacity=".85"/>
      <circle cx="-79.5" cy="-66" r="5" fill="${DS.gold}" stroke="${DS.ink}" stroke-width="1.2"/>
      <path d="M -79.5 -71 L -75.5 -66 L -79.5 -61 L -83.5 -66 Z" fill="${DS.rustLight}" stroke="${DS.ink}" stroke-width=".8"/>
      <rect x="-81.5" y="-156" width="2.6" height="38" fill="${dark}" stroke="${DS.ink}" stroke-width="1"/>
      <circle cx="-80.2" cy="-158" r="3" fill="${DS.gold}" stroke="${DS.ink}" stroke-width="1"/>
      <path d="M -81.5 -151 L -114 -142 L -81.5 -133 Z" fill="${DS.teal}" stroke="${DS.ink}" stroke-width="1.6" stroke-linejoin="round"/>
      <path d="M -85 -146 Q -96 -144 -106 -142" fill="none" stroke="${DS.gold}" stroke-width="1.3"/>
      <path d="M -81.5 -149 L -91 -142 L -81.5 -137 Z" fill="${DS.rustLight}" opacity=".85"/>
    </g>`;
  }

  // 中央门楼、金边青绿双门与阶梯
  g += `<g filter="url(#${P}-dShadow)">
    <rect x="-37" y="-75" width="74" height="5" fill="${DS.teal}" stroke="${DS.ink}" stroke-width="1.2"/>
    <rect x="-36" y="-70" width="72" height="7" fill="${shadow}" stroke="${DS.ink}" stroke-width="1.6"/>
    <rect x="-33" y="-63" width="66" height="47" fill="${light}" stroke="${DS.ink}" stroke-width="2"/>
    <path d="M 0 -63 V -16 M -33 -54 H 33" fill="none" stroke="${dark}" stroke-width=".8" opacity=".3"/>
    <path d="M -22 -16 L -22 -43 Q 0 -63 22 -43 L 22 -16 Z" fill="#3e2b1c" stroke="${DS.ink}" stroke-width="1.9" stroke-linejoin="round"/>
    <path d="M -19 -16 L -19 -42 Q 0 -59 19 -42 L 19 -16 Z" fill="${DS.teal}" stroke="${DS.gold}" stroke-width="1.2" stroke-linejoin="round"/>
    <path d="M 0 -58 V -16" fill="none" stroke="${DS.ink}" stroke-width="1.3" opacity=".7"/>
    <path d="M -19 -42 H 19 M -19 -30 H 19" fill="none" stroke="${DS.gold}" stroke-width=".9" opacity=".65"/>
    <circle cx="-9.5" cy="-35" r="1.5" fill="${DS.gold}"/><circle cx="9.5" cy="-35" r="1.5" fill="${DS.gold}"/>
    <circle cx="-9.5" cy="-23" r="1.5" fill="${DS.gold}"/><circle cx="9.5" cy="-23" r="1.5" fill="${DS.gold}"/>
    <rect x="-36" y="-64" width="5" height="48" fill="${light}" stroke="${DS.ink}" stroke-width="1.3"/>
    <rect x="31" y="-64" width="5" height="48" fill="${light}" stroke="${DS.ink}" stroke-width="1.3"/>
    <rect x="-39" y="-67" width="10" height="5" fill="${shadow}" stroke="${DS.ink}" stroke-width="1.1"/>
    <rect x="29" y="-67" width="10" height="5" fill="${shadow}" stroke="${DS.ink}" stroke-width="1.1"/>`;
  for (let i = 0; i < 4; i++) {
    const hw = 27 + i * 5, y = -14 + i * 4;
    g += `<rect x="${-hw}" y="${y}" width="${hw * 2}" height="4" fill="${i % 2 ? light : stone}" stroke="${DS.ink}" stroke-width="1"/>`;
  }
  g += `</g>`;

  return `<g transform="translate(${cx} ${baseY}) scale(${s})">${g}</g>`;
}

function dsSphinx(cx, baseY, s) {
  const g = `<rect x="-36" y="-9" width="72" height="9" rx="2" fill="${DS.stoneDark}" stroke="${DS.ink}" stroke-width="1.8"/>
    <path d="M -28 -18 Q -43 -25 -37 -8 Q -35 -4 -27 -8" fill="none" stroke="${DS.ink}" stroke-width="4" stroke-linecap="round"/>
    <path d="M -28 -18 Q -43 -25 -37 -8 Q -35 -4 -27 -8" fill="none" stroke="${DS.gold}" stroke-width="1.7" stroke-linecap="round"/>
    <path d="M -31 -9 Q -32 -27 -13 -29 L 7 -31 Q 20 -30 25 -20 L 21 -9 Z" fill="url(#${P}-dStone)" stroke="${DS.ink}" stroke-width="2" stroke-linejoin="round"/>
    <path d="M -30 -9 Q -34 -15 -23 -14 M -24 -8 L -30 -14" fill="none" stroke="${DS.ink}" stroke-width="1.6" opacity=".6"/>
    <path d="M -27 -12 Q -9 -21 10 -18 Q 18 -16 23 -11" fill="none" stroke="${DS.stoneShadow}" stroke-width="2" opacity=".5"/>
    <rect x="4" y="-15" width="25" height="6" rx="3" fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="1.6"/>
    <rect x="12" y="-10" width="26" height="5" rx="2.5" fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="1.5"/>
    <path d="M 10 -13 V -9 M 17 -13 V -9 M 25 -14 V -10 M 30 -11 V -8" fill="none" stroke="${DS.ink}" stroke-width="1" opacity=".55"/>
    <path d="M 7 -26 Q 3 -39 11 -50 Q 19 -57 29 -52 Q 38 -45 35 -30 L 29 -26 L 25 -34 L 15 -34 Z"
      fill="${DS.gold}" stroke="${DS.ink}" stroke-width="2" stroke-linejoin="round"/>
    <path d="M 10 -49 Q 17 -44 16 -33 M 15 -54 Q 21 -47 20 -34 M 31 -51 Q 27 -44 28 -32"
      fill="none" stroke="${DS.ink}" stroke-width="1.2" opacity=".45"/>
    <path d="M 17 -48 Q 24 -51 31 -48 L 32 -35 Q 28 -29 22 -28 Q 17 -31 16 -38 Z"
      fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="1.6" stroke-linejoin="round"/>
    <g fill="${DS.ink}">
      <ellipse cx="21" cy="-42" rx="1.5" ry=".9"/>
      <ellipse cx="29" cy="-42" rx="1.5" ry=".9"/>
    </g>
    <path d="M 25 -41 L 27 -37 M 22 -35 Q 25 -33 28 -35" fill="none" stroke="${DS.ink}" stroke-width="1.2" stroke-linecap="round"/>
    <path d="M 23 -28 L 23 -19 L 27 -19 L 28 -28 Z" fill="${DS.stone}" stroke="${DS.ink}" stroke-width="1.1"/>
    <path d="M 20 -47 Q 25 -50 30 -47" fill="none" stroke="${DS.ink}" stroke-width="1.3"/>`;
  return `<ellipse cx="${cx}" cy="${baseY - 1}" rx="${33 * s}" ry="${4 * s}" fill="${DS.shadow}" opacity=".18"/>
    <g transform="translate(${cx} ${baseY}) scale(${s})" filter="url(#${P}-dShadow)">${g}</g>`;
}

function dsLion(cx, baseY, s) {
  const g = `<ellipse cx="0" cy="0" rx="26" ry="4" fill="${DS.shadow}" opacity=".16"/>
    <path d="M 21 -10 Q 35 -15 32 -27 Q 30 -30 28 -27" fill="none" stroke="${DS.ink}" stroke-width="4" stroke-linecap="round"/>
    <path d="M 21 -10 Q 35 -15 32 -27 Q 30 -30 28 -27" fill="none" stroke="#d49b4f" stroke-width="1.8" stroke-linecap="round"/>
    <circle cx="29" cy="-29" r="3.2" fill="#8f532b" stroke="${DS.ink}" stroke-width="1.2"/>
    <path d="M -20 -8 Q -25 -22 -10 -24 L 8 -24 Q 20 -22 23 -10 L 18 -4 L -18 -4 Z"
      fill="#d6a254" stroke="${DS.ink}" stroke-width="2" stroke-linejoin="round"/>
    <path d="M 12 -23 Q 20 -19 22 -11" fill="none" stroke="${DS.stoneLight}" stroke-width="1.5" opacity=".4"/>
    <rect x="-1" y="-10" width="9" height="9" rx="3" fill="#e1b36a" stroke="${DS.ink}" stroke-width="1.6"/>
    <rect x="8" y="-10" width="9" height="9" rx="3" fill="#e1b36a" stroke="${DS.ink}" stroke-width="1.6"/>
    <path d="M -18 -9 Q -24 -18 -15 -21 Q -4 -25 2 -19 Q 8 -14 0 -9 Z" fill="${DS.stoneLight}" opacity="0"/>
    <path d="M -33 -22 Q -36 -36 -24 -40 Q -12 -43 -6 -32 Q -4 -22 -14 -17 Q -26 -14 -33 -22 Z"
      fill="#9b5c30" stroke="${DS.ink}" stroke-width="2" stroke-linejoin="round"/>
    <path d="M -29 -29 Q -23 -35 -17 -31 M -29 -21 Q -23 -17 -16 -22" fill="none" stroke="${DS.ink}" stroke-width="1" opacity=".4"/>
    <ellipse cx="-22" cy="-27" rx="9" ry="8.5" fill="#e3b46a" stroke="${DS.ink}" stroke-width="1.6"/>
    <path d="M -30 -33 L -28 -38 L -24 -34 M -20 -35 L -17 -40 L -14 -34" fill="#e3b46a" stroke="${DS.ink}" stroke-width="1.4" stroke-linejoin="round"/>
    <path d="M -28 -29 Q -25 -31 -22 -29 M -21 -29 Q -18 -31 -16 -29" fill="none" stroke="${DS.ink}" stroke-width="1.3" stroke-linecap="round"/>
    <path d="M -23 -26 L -21 -25 L -24 -24 Z" fill="${DS.ink}"/>
    <path d="M -25 -22 Q -22 -20 -18 -22" fill="none" stroke="${DS.ink}" stroke-width="1.2" stroke-linecap="round"/>
    <path d="M -18 -8 Q -24 -4 -28 -7 M 18 -8 Q 23 -4 26 -7" fill="none" stroke="${DS.ink}" stroke-width="1.5" stroke-linecap="round"/>`;
  return `<g transform="translate(${cx} ${baseY}) scale(${s})" filter="url(#${P}-dShadow)">${g}</g>`;
}

function dsPot(cx, baseY, s) {
  const g = `<ellipse cx="0" cy="0" rx="9" ry="2.2" fill="${DS.shadow}" opacity=".15"/>
    <path d="M -7 0 Q -11 -8 -6 -14 L 6 -14 Q 11 -8 7 0 Z" fill="${DS.rustLight}" stroke="${DS.ink}" stroke-width="1.6" stroke-linejoin="round"/>
    <rect x="-8" y="-17" width="16" height="4" rx="1.4" fill="${DS.stoneLight}" stroke="${DS.ink}" stroke-width="1.4"/>
    <path d="M -7 -6 Q 0 -4 7 -6" fill="none" stroke="${DS.cream}" stroke-width="1.3"/>
    <path d="M -4 -13 Q -6 -8 -5 -3" fill="none" stroke="${DS.cream}" stroke-width="1" opacity=".65"/>`;
  return `<g transform="translate(${cx} ${baseY}) scale(${s})" filter="url(#${P}-dShadow)">${g}</g>`;
}

function dsBones(cx, baseY, s) {
  const g = `<ellipse cx="0" cy="0" rx="12" ry="2" fill="${DS.shadow}" opacity=".14"/>
    <path d="M -11 -3 Q -14 -9 -8 -10 Q -3 -11 -2 -6 Q -1 0 -7 -1 Z" fill="${DS.cream}" stroke="${DS.ink}" stroke-width="1.3" stroke-linejoin="round"/>
    <circle cx="-8.5" cy="-6.5" r="1.2" fill="${DS.ink}"/><circle cx="-5" cy="-6.7" r="1" fill="${DS.ink}"/>
    <path d="M 2 -2 Q 5 -8 12 -8 M 2 -5 Q 5 -10 11 -10 M 4 -11 Q 9 -7 14 -5" fill="none" stroke="${DS.cream}" stroke-width="2.4" stroke-linecap="round"/>
    <path d="M 2 -2 Q 5 -8 12 -8 M 2 -5 Q 5 -10 11 -10 M 4 -11 Q 9 -7 14 -5" fill="none" stroke="${DS.ink}" stroke-width=".8" opacity=".55"/>`;
  return `<g transform="translate(${cx} ${baseY}) scale(${s})">${g}</g>`;
}

function dsSign(x, y, w, h) {
  return `<g filter="url(#${P}-dShadow)">
    <rect x="${x}" y="${y}" width="${w}" height="${h}" rx="3" fill="${DS.cream}" stroke="${DS.ink}" stroke-width="2.2"/>
    <rect x="${x + 3.5}" y="${y + 3.5}" width="${w - 7}" height="${h - 7}" rx="2" fill="none" stroke="${DS.gold}" stroke-width="1.2"/>
    <text x="${x + w / 2}" y="${y + h * .52}" text-anchor="middle" font-family="STHupo, sans-serif" font-size="13" fill="${DS.ink}">荒野狂野</text>
    <text x="${x + w / 2}" y="${y + h * .82}" text-anchor="middle" font-family="Cooper, sans-serif" font-size="6.2" letter-spacing="1.2" fill="${DS.ink}">WILD DESERT</text>
  </g>`;
}

/* 顶部留白 / 远景 */
function dsBackdrop() {
  let s = `<rect width="375" height="812" fill="${DS.paper}"/>
    <rect width="375" height="150" fill="url(#${P}-dSky)"/>
    ${dsCloud(98, 58, .5)}
    ${dsCloud(246, 44, .4)}
    ${dsPyramid(150, 150, 178, 102, '#e5cea8', '#b6986c')}
    ${dsPyramid(326, 150, 106, 72, '#ead4b1', '#bea077')}
    ${dsSun(347, 113, 9)}
    ${dsCloud(29, 103, .72)}
    ${dsCloud(259, 99, .6)}
    ${dsMesa(54, 150, 58, 25, '#d8bd93')}
    ${dsMesa(221, 150, 65, 28, '#d8bd93')}
    ${dsPyramid(128, 150, 50, 30, '#dfc69c', '#ad8b5d')}
    ${dsPyramid(292, 150, 38, 23, '#e1ca9f', '#ad8b5d')}
    <rect y="150" width="375" height="662" fill="url(#${P}-dSand)"/>
    <rect y="150" width="375" height="662" fill="url(#${P}-dGrid)"/>
    ${dsDune(72, 154, 158, 20, '#ecd6af', '#bf9b69', 1.1, .92)}
    ${dsDune(306, 155, 142, 18, '#ecd6af', '#bf9b69', 1.1, .92)}
    ${dsGroundTexture()}`;
  return s;
}

/* 赛道上方 + 三条行间带：把遗迹/石头/枯树/动物安排在赛道之外的空白里 */
function dsTopBand() {
  let s = '';
  s += dsPalm(8, 148, .9, true, -4);
  s += dsArch(56, 148, 44, 38);
  s += dsObelisk(119, 148, 44, -2);
  s += dsPalm(148, 148, .72, false, 3);
  s += dsPalm(366, 148, .78, true, 4);
  s += dsBust(188, 148, .45, { nose: false });
  s += dsPylon(212, 148, 50, 39);
  s += dsVulture(228, 112, .42, true);
  s += dsRock(284, 148, .6);
  s += dsCactus(309, 148, .55);
  s += dsRock(330, 148, .48);
  return s;
}

function dsBand0() {
  let s = '';
  s += dsShrine(53, 242, 58, 49);
  s += dsVulture(98, 195, .44, true);
  s += dsBust(132, 242, .55, { nose: false });
  s += dsDeadTree(172, 242, .88);
  s += dsArch(204, 242, 58, 52);
  s += dsVulture(233, 191, .46, false);
  s += dsPalm(289, 242, .62, false, -4);
  s += dsCactus(318, 242, .55);
  s += dsPot(119, 242, .45);
  s += dsBones(161, 242, .55);
  s += dsRock(333, 242, .5);
  return s;
}

function dsBand1() {
  let s = '';
  s += dsSphinx(82, 338, .82);
  s += dsObelisk(128, 338, 53, -2);
  s += dsVulture(125, 286, .4, false);
  s += dsPortico(148, 338, 64, 52);
  s += dsDeadTree(241, 338, .88);
  s += dsVulture(238, 285, .43, true);
  s += dsLion(284, 338, .76);
  s += dsRock(312, 338, .54);
  s += dsCactus(328, 338, .5);
  s += dsRock(116, 338, .45);
  s += dsPot(208, 338, .45);
  s += dsBones(264, 338, .5);
  return s;
}

function dsBand2() {
  let s = '';
  s += dsPylon(51, 434, 62, 51);
  s += dsColumns(124, 432, 58, 52);
  s += dsVulture(135, 383, .45, false);
  s += dsBust(213, 434, .55, { nose: false });
  s += dsPalm(266, 434, .62, false, 4);
  s += dsVulture(268, 379, .42, true);
  s += dsRock(299, 434, .8);
  s += dsCactus(325, 434, .55);
  s += dsShrub(115, 434, .8);
  s += dsPot(195, 434, .42);
  s += dsBones(238, 434, .5);
  return s;
}

/* 前景：棋盘预览可见的沙丘遗迹景观（主预览中被 HUD 挡住一部分） */
function dsForeground() {
  let s = '';
  s += dsDune(76, 505, 160, 28, '#ecd7b0', '#bd9863', 1.1, .95);
  s += dsDune(300, 511, 150, 27, '#ecd7b0', '#bd9863', 1.1, .95);
  s += dsRock(24, 516, .72);
  s += dsShrub(52, 508, 1.0);
  s += dsRock(350, 522, .78);
  s += dsShrub(326, 512, 1.0);

  // 两侧的远景遗迹：断柱 / 枯棕榈
  s += dsColumns(63, 702, 62, 128);
  s += dsPalm(34, 762, 1.1, false, -5);
  s += dsVulture(76, 571, .7, false);
  s += dsPalm(345, 748, 1.08, true, 5);
  s += dsRock(319, 706, 1.0);
  s += dsShrub(296, 724, 1.55);

  // 中央：沙海金字塔要塞（替换人物巨像，填满下半部空间）
  s += dsDune(188, 812, 370, 30, '#e8d1a4', '#bf9964', 1.2, .9);
  s += dsDune(22, 798, 140, 26, '#ecd7b0', '#bd9863', 1.1, .95);
  s += dsDune(354, 800, 140, 26, '#ecd7b0', '#bd9863', 1.1, .95);
  s += dsFortress(188, 752, 1.02);
  s += dsDune(188, 782, 255, 36, '#e6ce9f', '#bf9964', 1.25, 1);
  s += dsRock(118, 780, 1.0);
  s += dsSign(126, 768, 124, 38);

  // 前景细节：秃鹫（停在金字塔顶）、狮子、陶罐、兽骨、仙人掌
  s += dsVulture(188, 752 - 166 * 1.02 + 1, .6, true);
  s += dsLion(295, 786, .92);
  s += dsRock(289, 797, 1.0);
  s += dsPot(60, 792, 1.1);
  s += dsPot(82, 800, .68);
  s += dsBones(96, 808, .95);
  s += dsCactus(104, 792, .85);
  s += dsCactus(274, 806, .68);
  s += dsShrub(130, 810, .95);
  s += dsShrub(252, 812, .85);
  s += dsRock(352, 792, .85);
  s += dsRock(16, 806, .75);

  // 沙丘纹理线（不构成路）
  s += `<g fill="none" stroke="#b08a58" stroke-width="1.1" opacity=".35" stroke-linecap="round">
    <path d="M 18 552 q 38 -10 76 0"/><path d="M 268 548 q 42 -10 84 0"/>
    <path d="M 86 790 q 38 -5 76 0"/><path d="M 210 806 q 48 -6 96 0"/>
  </g>`;
  return s;
}

function dsProps() {
  return dsTopBand() + dsBand0() + dsBand1() + dsBand2() + dsForeground();
}

function buildScene(phase, viewBox) {
  const gameBg = phase === 'gamebg';
  const exportMode = phase === 'export' || gameBg;
  P = 'd' + Math.random().toString(36).slice(2, 6);
  const defs = defsSVG() + dsDefs();
  let body = '';
  body += dsBackdrop();
  body += dsProps();
  body += paperOverlay();
  body += roadSVG(exportMode);
  if (gameBg) {
    // 游戏底图：只保留环境、纸纹、赛道与起终点门体；站号/特殊格/终点牌由 Flutter 叠加。
    body += startGate(tilesExact[0]);
    body += finishGate(finish, false);
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${viewBox || '0 0 375 812'}" preserveAspectRatio="xMidYMid slice">${defs}${body}</svg>`;
  }
  body += stationsSVG(exportMode);
  if (!exportMode) {
    if (phase && phase !== 'main') body += hopFx(phase);
    body += tokensSVG(phase);
    // 透明点击热区：点任意站点弹出说明（不是导出的底图内容）
    let hits = '';
    for (let i = 0; i < 31; i++) {
      const t = tiles[i];
      if (!t) continue;
      hits += `<circle cx="${t.x}" cy="${t.y}" r="18" fill="${DS.ink}" fill-opacity=".001" data-ds="${i}" style="cursor:pointer"/>`;
    }
    body += `<g id="ds-hits">${hits}</g>`;
  }
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${viewBox || '0 0 375 812'}" preserveAspectRatio="xMidYMid slice">${defs}${body}</svg>`;
}

const DS_SPECIAL = {
  3: ['兽径', '走兽踩出的捷径，沿箭头方向前进。'],
  7: ['捕兽夹', '藏在沙草里的铁夹，小心被绊住。'],
  11: ['宝箱', '遗迹里的宝箱，踩中可得分。'],
  14: ['流沙', '松动的沙坑，后退一格。'],
  18: ['宝箱', '遗迹里的宝箱，踩中可得分。'],
  22: ['捕兽夹', '藏在沙草里的铁夹，小心被绊住。'],
  26: ['兽径', '走兽踩出的捷径，沿箭头方向前进。']
};

function dsStationInfo(i) {
  if (i === 0) return '<b>起点</b>从兽径出发，踏上荒野。';
  if (i === 30) return '<b>终点</b>穿过遗迹与沙丘，完成本场。';
  const sp = DS_SPECIAL[i];
  return `<b>第 ${i} 站</b>${sp ? sp[0] + '：' + sp[1] : '兽径上的普通站点，继续向前。'}`;
}

(function () {
  const wrap = document.getElementById('scene-wrap');
  const screen = document.querySelector('.screen');
  if (!wrap || !screen) return;
  let tip = document.getElementById('ds-tip');
  if (!tip) {
    tip = document.createElement('div');
    tip.id = 'ds-tip';
    screen.appendChild(tip);
  }
  const hide = () => { tip.style.display = 'none'; };
  wrap.addEventListener('click', (e) => {
    const target = e.target && e.target.closest ? e.target.closest('[data-ds]') : null;
    if (!target) { hide(); return; }
    const i = +target.getAttribute('data-ds');
    tip.innerHTML = dsStationInfo(i);
    tip.style.display = 'block';
    const sr = screen.getBoundingClientRect();
    let x = e.clientX - sr.left + 12;
    let y = e.clientY - sr.top + 12;
    if (x + tip.offsetWidth > 363) x = e.clientX - sr.left - tip.offsetWidth - 12;
    if (y + tip.offsetHeight > 800) y = e.clientY - sr.top - tip.offsetHeight - 12;
    tip.style.left = Math.max(8, x) + 'px';
    tip.style.top = Math.max(8, y) + 'px';
  });
  document.addEventListener('click', (e) => {
    if (!e.target || !e.target.closest || !e.target.closest('#scene-wrap')) hide();
  });
})();
