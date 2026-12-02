// AURU MUSIC — App Store screenshot generator.
// Renders the app's real layout (sizes, colors and copy taken from the SwiftUI sources) as HTML.
//   index.html?mode=raw&s=home&lang=en&w=430&h=932   → one full-screen "running" screenshot
//   index.html?mode=promo&s=1&lang=en&w=430&h=932    → one marketing slide (caption + phone)
// lang=zh still works for a Chinese set; render.cjs only produces English.
const Q = new URLSearchParams(location.search);
const MODE = Q.get('mode') || 'promo';
const LANG = Q.get('lang') || 'en';
const VW = +Q.get('w') || 430;
const VH = +Q.get('h') || 932;
const ZH = LANG === 'zh';

const PURPLE = '#BF5AF2', BLUE = '#0A84FF';

// ---------------------------------------------------------------- strings
const T = ZH ? {
  home: '首页', plaza: '广场', library: '资料库', settings: '设置', recent: '最近播放', top: '播放排行',
  songTab: '歌曲', videoTab: '视频', plays: '次播放', nowPlaying: '正在播放', librarySongs: '歌曲',
  playlists: '歌单', artists: '艺人', recognize: '听歌识曲', recognizing: '正在聆听…', stop: '停止识别',
  sortTitle: '标题', online: '在线', plazaSearch: '搜索歌曲、艺人、用户或地区…', onlineUsers: '在线用户', shuffle: '随机',
  listen: '听听看', people: (n) => `${n}人`, video: '视频', tracks: '首歌曲',
} : {
  home: 'Home', plaza: 'Plaza', library: 'Library', settings: 'Setting', recent: 'Recently Played', top: 'Top Played',
  songTab: 'Songs', videoTab: 'Videos', plays: 'plays', nowPlaying: 'Now Playing', librarySongs: 'Songs',
  playlists: 'Playlists', artists: 'Artists', recognize: 'Recognize Music', recognizing: 'Listening…', stop: 'Stop Listening',
  sortTitle: 'Title', online: 'Online', plazaSearch: 'Search songs, artists, people or places…', onlineUsers: 'Online', shuffle: 'Shuffle',
  listen: 'Listen', people: (n) => `${n} people`, video: 'Video', tracks: 'tracks',
};

// Fictional songs and artists, so the screenshots carry no third-party rights.
const SONGS = ZH ? [
  { t: '午夜极光', a: '北屿乐队', al: '极光档案', d: '4:12', n: 46 },
  { t: '海风来信', a: '苏晚', al: '夏日便签', d: '3:38', n: 38 },
  { t: '城市漫游者', a: '陈默', al: '不眠之城', d: '3:56', n: 31 },
  { t: 'Neon Drift', a: 'Luma Coast', al: 'Night Signals', d: '3:21', n: 27 },
  { t: '慢一点也没关系', a: '夏栀', al: '慢慢来', d: '4:05', n: 22 },
  { t: '云端独白', a: '白昼计划', al: '云端', d: '3:47', n: 19 },
  { t: 'Paper Moon Walk', a: 'The Quiet Owls', al: 'Paper Moon', d: '3:15', n: 15 },
  { t: '晚风与你', a: '江小屿', al: '晚风', d: '4:28', n: 12 },
  { t: '星屑', a: 'Mira', al: 'Stardust', d: '3:02', n: 9 },
] : [
  { t: 'Midnight Aurora', a: 'North Isle', al: 'Aurora Files', d: '4:12', n: 46 },
  { t: 'Letters from the Sea', a: 'Juniper Lane', al: 'Summer Notes', d: '3:38', n: 38 },
  { t: 'City Wanderer', a: 'Milo Chen', al: 'Sleepless City', d: '3:56', n: 31 },
  { t: 'Neon Drift', a: 'Luma Coast', al: 'Night Signals', d: '3:21', n: 27 },
  { t: 'Slow Is Fine', a: 'Ivy Hart', al: 'Take Your Time', d: '4:05', n: 22 },
  { t: 'Cloud Monologue', a: 'Daylight Project', al: 'Above', d: '3:47', n: 19 },
  { t: 'Paper Moon Walk', a: 'The Quiet Owls', al: 'Paper Moon', d: '3:15', n: 15 },
  { t: 'Evening Breeze', a: 'Rowan Bay', al: 'Breeze', d: '4:28', n: 12 },
  { t: 'Stardust', a: 'Mira', al: 'Stardust', d: '3:02', n: 9 },
];
SONGS.forEach((s, i) => (s.c = i));

// Original lyrics written for these screenshots.
const LYRICS = ZH ? [
  '城市的灯一盏一盏熄灭', '耳机里还留着你的旋律', '我把心事折成纸飞机', '飞向北方那片极光里',
  '午夜的风轻轻吹过窗台', '每一个音符都在发光', '就算世界安静得只剩下我', '也有歌声陪我到天亮',
] : [
  'City lights are fading one by one', 'Your melody still lingers in my ears', 'I fold my thoughts into a paper plane',
  'And send it north into the aurora', 'Midnight wind drifts by', 'Every note is glowing in the dark',
  'Even when the world falls quiet', "There's a song to keep me till the dawn",
];

// ---------------------------------------------------------------- icons (SF Symbol look-alikes)
let uid = 0;
const nid = (p) => `${p}${++uid}`;
function gearPath() {
  const n = 8, ro = 11, ri = 8.4, cx = 12, cy = 12; let d = '';
  for (let i = 0; i < n * 4; i++) {
    const a = (i / (n * 4)) * Math.PI * 2 - Math.PI / 2 + Math.PI / (n * 4);
    const r = (i % 4 === 0 || i % 4 === 1) ? ro : ri;
    d += (i ? 'L' : 'M') + (cx + r * Math.cos(a)).toFixed(2) + ' ' + (cy + r * Math.sin(a)).toFixed(2);
  }
  return d + 'Z M15.4 12a3.4 3.4 0 1 0-6.8 0 3.4 3.4 0 1 0 6.8 0Z';
}
const F = (d, extra = '') => `<path d="${d}" ${extra}/>`;
const S = (d) => `<path d="${d}" fill="none" stroke="currentColor" stroke-width="SW" stroke-linecap="round" stroke-linejoin="round"/>`;
const ICONS = {
  house: F('M12 2.8 1.9 11.3c-.6.5-.2 1.4.5 1.4H4.6v7.9c0 .7.5 1.2 1.2 1.2h4v-6h4.4v6h4c.7 0 1.2-.5 1.2-1.2v-7.9h2.2c.7 0 1.1-.9.5-1.4z'),
  sparkles: F('M10 1.5c.6 5.2 2.8 7.4 8 8-5.2.6-7.4 2.8-8 8-.6-5.2-2.8-7.4-8-8 5.2-.6 7.4-2.8 8-8zM18.6 13.2c.3 2.7 1.4 3.8 4.1 4.1-2.7.3-3.8 1.4-4.1 4.1-.3-2.7-1.4-3.8-4.1-4.1 2.7-.3 3.8-1.4 4.1-4.1zM19 1.5c.2 1.6.9 2.3 2.5 2.5-1.6.2-2.3.9-2.5 2.5-.2-1.6-.9-2.3-2.5-2.5 1.6-.2 2.3-.9 2.5-2.5z'),
  library: () => { const m = nid('m'); return `<defs><mask id="${m}"><rect width="24" height="24" fill="#fff"/><path fill="#000" d="M10 10.2v6.1a2.1 2.1 0 1 0 1.4 2V12.5l3.6-.9v3.3a2.1 2.1 0 1 0 1.4 2V9.6c0-.4-.4-.7-.8-.6z"/></mask></defs><rect x="7.5" y="1.4" width="9" height="1.6" rx=".8"/><rect x="5.2" y="4.1" width="13.6" height="1.6" rx=".8"/><rect x="3" y="7" width="18" height="15.4" rx="3" mask="url(#${m})"/>`; },
  gear: F(gearPath(), 'fill-rule="evenodd"'),
  search: S('M10.5 4a6.5 6.5 0 1 1 0 13 6.5 6.5 0 0 1 0-13zM15.4 15.4 21 21'),
  folderPlus: S('M12 19.5H5.5a2 2 0 0 1-2-2v-11a2 2 0 0 1 2-2h3.8l2.2 2.3h7a2 2 0 0 1 2 2V12M18 14.5v6.5M14.75 17.75h6.5'),
  play: F('M7 4.3v15.4c0 .9 1 1.4 1.7.9l11.8-7.7c.7-.4.7-1.4 0-1.8L8.7 3.4C8 2.9 7 3.4 7 4.3z'),
  pause: '<rect x="5.5" y="3.5" width="4.6" height="17" rx="1.3"/><rect x="13.9" y="3.5" width="4.6" height="17" rx="1.3"/>',
  fwd: F('M1.5 6.4v11.2c0 .8.9 1.2 1.5.8l8.2-5.6v4.8c0 .8.9 1.2 1.5.8l9-6.1c.5-.4.5-1.2 0-1.6l-9-6.1c-.6-.4-1.5 0-1.5.8v4.8L3 5.6c-.6-.4-1.5 0-1.5.8z'),
  back: F('M22.5 6.4v11.2c0 .8-.9 1.2-1.5.8l-8.2-5.6v4.8c0 .8-.9 1.2-1.5.8l-9-6.1c-.5-.4-.5-1.2 0-1.6l9-6.1c.6-.4 1.5 0 1.5.8v4.8L21 5.6c.6-.4 1.5 0 1.5.8z'),
  shuffle: S('M2.5 7h3.2c2 0 3.4 1 4.4 2.7l2.6 4.6c1 1.7 2.4 2.7 4.4 2.7h3.9M2.5 17h3.2c2 0 3.4-1 4.4-2.7M13.3 9.7c1-1.7 2.4-2.7 4.4-2.7h3.9M18.6 4.3 21.3 7l-2.7 2.7M18.6 14.3l2.7 2.7-2.7 2.7'),
  repeat: S('M3.5 11.5V9.8A2.8 2.8 0 0 1 6.3 7h14.2M17.5 3.8 20.7 7l-3.2 3.2M20.5 12.5v1.7a2.8 2.8 0 0 1-2.8 2.8H3.5M6.5 20.2 3.3 17l3.2-3.2'),
  textPlus: S('M3 6h12M3 11h12M3 16h7M18 13v8M14 17h8'),
  chevDown: S('M5 9l7 7 7-7'), chevRight: S('M9 5l7 7-7 7'), chevLeft: S('M15 4.5 7.5 12l7.5 7.5'),
  person: S('M12 2.5a9.5 9.5 0 1 1 0 19 9.5 9.5 0 0 1 0-19zM12 6.8a3.2 3.2 0 1 1 0 6.4 3.2 3.2 0 0 1 0-6.4zM5.8 18.6c1.4-2 3.6-3.1 6.2-3.1s4.8 1.1 6.2 3.1'),
  plus: S('M12 5v14M5 12h14'), minus: S('M5 12h14'),
  down: S('M12 2.5a9.5 9.5 0 1 1 0 19 9.5 9.5 0 0 1 0-19zM12 7.2v9.3M8 12.6l4 4 4-4'),
  check: () => '<circle cx="12" cy="12" r="10"/><path d="M7.5 12.3l3 3 6-6.4" fill="none" stroke="#111" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>',
  noteList: S('M3 6h10M3 11h10M3 16h6') + F('M16.5 4.2v10.6a2.7 2.7 0 1 0 1.6 2.5V8.1l3.4-.9V3.4z'),
  mic: S('M14.5 3.5a5 5 0 0 1 5 5 5 5 0 0 1-5 5 5 5 0 0 1-5-5 5 5 0 0 1 5-5zM10.8 11.7 3.6 19.6l.9.9 7.9-7.2'),
  note: F('M10.5 3v12.3A3.4 3.4 0 1 0 12.6 18.4V7.9c2.6.3 4.5 1.5 5.6 3.4.4-3.4-2.1-6.2-5.6-7L10.5 3z'),
  wave: '<rect x="2" y="9.5" width="2.2" height="5" rx="1.1"/><rect x="5.8" y="6" width="2.2" height="12" rx="1.1"/><rect x="9.6" y="2.5" width="2.2" height="19" rx="1.1"/><rect x="13.4" y="7" width="2.2" height="10" rx="1.1"/><rect x="17.2" y="4.5" width="2.2" height="15" rx="1.1"/><rect x="21" y="9.5" width="2.2" height="5" rx="1.1"/>',
  ellipsis: '<circle cx="5" cy="12" r="2"/><circle cx="12" cy="12" r="2"/><circle cx="19" cy="12" r="2"/>',
  sort: S('M7.5 4v16M4 7.5 7.5 4 11 7.5M16.5 20V4M13 16.5l3.5 3.5 3.5-3.5'),
  stop: '<rect x="5" y="5" width="14" height="14" rx="2.5"/>',
  xmark: S('M6 6l12 12M18 6 6 18'),
  personCircle: S('M12 2.5a9.5 9.5 0 1 1 0 19 9.5 9.5 0 0 1 0-19zM12 6.8a3.2 3.2 0 1 1 0 6.4 3.2 3.2 0 0 1 0-6.4zM5.8 18.6c1.4-2 3.6-3.1 6.2-3.1s4.8 1.1 6.2 3.1'),
  stack: S('M6.5 4.5h11M4.5 7.5h15') + '<rect x="2.5" y="10" width="19" height="11" rx="2.5"/>',
  playRect: () => { const m = nid('m'); return `<defs><mask id="${m}"><rect width="24" height="24" fill="#fff"/><path fill="#000" d="M10 8.6v6.8c0 .5.5.8.9.5l5.2-3.4c.4-.2.4-.8 0-1L10.9 8.1c-.4-.3-.9 0-.9.5z"/></mask></defs><rect x="2" y="4" width="20" height="16" rx="3.5" mask="url(#${m})"/>`; },
  xcircle: () => '<circle cx="12" cy="12" r="10"/><path d="M8.5 8.5l7 7M15.5 8.5l-7 7" stroke="#1c1c24" stroke-width="2.2" stroke-linecap="round"/>',
  pin: S('M12 2.8a6 6 0 0 1 6 6c0 4.4-6 10.7-6 10.7s-6-6.3-6-10.7a6 6 0 0 1 6-6zM12 6.8a2 2 0 1 1 0 4 2 2 0 0 1 0-4zM6 21.2h12'),
};
function ic(name, size = 20, color = 'currentColor', sw = 2) {
  let body = ICONS[name]; if (typeof body === 'function') body = body();
  body = body.replace(/SW/g, sw);
  return `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="${color}" style="color:${color};flex:none">${body}</svg>`;
}

// ---------------------------------------------------------------- cover art (generated, original)
function cover(i, size, r) {
  const g = nid('g'), g2 = nid('g'), b = nid('b');
  const bodies = [
    // 0 aurora ribbons, echoing the app icon
    `<defs><linearGradient id="${g}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#0b1440"/><stop offset="1" stop-color="#050816"/></linearGradient>
     <linearGradient id="${g2}" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#3ff2d3"/><stop offset=".5" stop-color="#5a8bff"/><stop offset="1" stop-color="#c46bff"/></linearGradient>
     <filter id="${b}"><feGaussianBlur stdDeviation="3.2"/></filter></defs>
     <rect width="100" height="100" fill="url(#${g})"/>
     <path d="M-10 70 C20 40 35 85 60 55 S95 20 110 35" stroke="url(#${g2})" stroke-width="14" fill="none" filter="url(#${b})" opacity=".9"/>
     <path d="M-10 78 C25 52 40 92 65 64 S98 34 110 44" stroke="url(#${g2})" stroke-width="3" fill="none" opacity=".9"/>
     ${stars(18, 7)}`,
    // 1 sea + sun
    `<defs><linearGradient id="${g}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7fd6ff"/><stop offset=".55" stop-color="#2f7fd8"/><stop offset="1" stop-color="#0e3a7a"/></linearGradient></defs>
     <rect width="100" height="100" fill="url(#${g})"/><circle cx="68" cy="40" r="15" fill="#fff4cf" opacity=".95"/>
     ${[58, 66, 74, 82, 90].map((y, k) => `<path d="M0 ${y} Q12 ${y - 4} 25 ${y} T50 ${y} T75 ${y} T100 ${y}" stroke="#fff" stroke-opacity="${0.55 - k * 0.08}" stroke-width="2" fill="none"/>`).join('')}`,
    // 2 night city
    `<defs><linearGradient id="${g}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2a1052"/><stop offset="1" stop-color="#ff5d8f"/></linearGradient></defs>
     <rect width="100" height="100" fill="url(#${g})"/><circle cx="30" cy="30" r="10" fill="#ffe3f1" opacity=".9"/>
     <path d="M0 100V70h8v-12h9v18h6V52h10v24h5V62h9v14h7V46h11v30h6V58h9v18h8V66h12v34z" fill="#140726"/>
     ${[[14, 64], [27, 60], [28, 70], [50, 54], [52, 64], [72, 66], [86, 72]].map(([x, y]) => `<rect x="${x}" y="${y}" width="2" height="2" fill="#ffd36e"/>`).join('')}`,
    // 3 synthwave grid
    `<defs><linearGradient id="${g}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#12002b"/><stop offset=".55" stop-color="#4b0f6b"/><stop offset="1" stop-color="#12002b"/></linearGradient>
     <linearGradient id="${g2}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffd166"/><stop offset="1" stop-color="#ff3d9a"/></linearGradient></defs>
     <rect width="100" height="100" fill="url(#${g})"/><circle cx="50" cy="48" r="20" fill="url(#${g2})"/>
     ${[40, 45, 50, 55].map((y) => `<rect x="25" y="${y}" width="50" height="${1.4}" fill="#12002b"/>`).join('')}
     <rect y="58" width="100" height="42" fill="#12002b"/>
     ${[62, 67, 74, 84, 97].map((y) => `<line x1="0" y1="${y}" x2="100" y2="${y}" stroke="#ff3d9a" stroke-width=".8"/>`).join('')}
     ${[-60, -30, 0, 30, 60, 90, 130, 160].map((x) => `<line x1="50" y1="58" x2="${x}" y2="100" stroke="#ff3d9a" stroke-width=".8"/>`).join('')}`,
    // 4 pastel blobs
    `<defs><linearGradient id="${g}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffd6c2"/><stop offset="1" stop-color="#f7a1c4"/></linearGradient><filter id="${b}"><feGaussianBlur stdDeviation="6"/></filter></defs>
     <rect width="100" height="100" fill="url(#${g})"/><circle cx="28" cy="70" r="26" fill="#fff" opacity=".55" filter="url(#${b})"/>
     <circle cx="74" cy="30" r="20" fill="#ff8fb1" opacity=".7" filter="url(#${b})"/><circle cx="62" cy="64" r="12" fill="#fff" opacity=".9"/>`,
    // 5 clouds
    `<defs><linearGradient id="${g}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#4c6fff"/><stop offset="1" stop-color="#a7c4ff"/></linearGradient><filter id="${b}"><feGaussianBlur stdDeviation="2.5"/></filter></defs>
     <rect width="100" height="100" fill="url(#${g})"/>
     <g fill="#fff" filter="url(#${b})" opacity=".92"><ellipse cx="30" cy="70" rx="26" ry="10"/><ellipse cx="45" cy="62" rx="16" ry="12"/><ellipse cx="72" cy="40" rx="20" ry="7"/><ellipse cx="80" cy="34" rx="10" ry="8"/></g>`,
    // 6 crescent moon
    `<defs><radialGradient id="${g}" cx=".3" cy=".3" r="1"><stop offset="0" stop-color="#23356e"/><stop offset="1" stop-color="#070b1f"/></radialGradient></defs>
     <rect width="100" height="100" fill="url(#${g})"/><circle cx="56" cy="46" r="24" fill="#f6e7b4"/><circle cx="66" cy="38" r="22" fill="#0f1838"/>${stars(22, 3)}`,
    // 7 sunset stripes
    `<defs><linearGradient id="${g}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ff9a3c"/><stop offset=".6" stop-color="#ff3f6c"/><stop offset="1" stop-color="#6a1b9a"/></linearGradient></defs>
     <rect width="100" height="100" fill="url(#${g})"/><circle cx="50" cy="62" r="26" fill="#ffe08a"/>
     ${[62, 69, 75, 80, 84].map((y, k) => `<rect y="${y}" width="100" height="${1.5 + k * 0.7}" fill="#ff3f6c"/>`).join('')}`,
    // 8 stardust
    `<defs><radialGradient id="${g}" cx=".5" cy=".5" r=".75"><stop offset="0" stop-color="#3a2a12"/><stop offset="1" stop-color="#050505"/></radialGradient></defs>
     <rect width="100" height="100" fill="url(#${g})"/>${stars(60, 11, '#ffd77a')}<circle cx="50" cy="50" r="5" fill="#ffe7a8"/>`,
  ];
  return `<div style="width:${size}px;height:${size}px;border-radius:${r}px;overflow:hidden;flex:none;box-shadow:0 ${size * 0.06}px ${size * 0.24}px rgba(0,0,0,.35)">
    <svg width="${size}" height="${size}" viewBox="0 0 100 100" preserveAspectRatio="xMidYMid slice">${bodies[i % bodies.length]}</svg></div>`;
}
function rng(seed) { let s = seed >>> 0; return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296); }
function stars(n, seed, color = '#fff') {
  const r = rng(seed); let out = '';
  for (let k = 0; k < n; k++) out += `<circle cx="${(r() * 100).toFixed(1)}" cy="${(r() * 100).toFixed(1)}" r="${(0.3 + r() * 0.8).toFixed(2)}" fill="${color}" opacity="${(0.4 + r() * 0.6).toFixed(2)}"/>`;
  return out;
}

// ---------------------------------------------------------------- shared chrome
function chrome(w, h) {
  return `<div class="status"><span class="time">9:41</span><span class="right">
    <svg width="19" height="12" viewBox="0 0 19 12" fill="#fff"><rect x="0" y="8" width="3.2" height="4" rx=".8"/><rect x="5" y="5.5" width="3.2" height="6.5" rx=".8"/><rect x="10" y="3" width="3.2" height="9" rx=".8"/><rect x="15" y="0" width="3.2" height="12" rx=".8"/></svg>
    <svg width="17" height="12" viewBox="0 0 17 12" fill="#fff"><path d="M8.5 2.3c2.4 0 4.6.9 6.3 2.5l1.2-1.2A10.6 10.6 0 0 0 8.5.6 10.6 10.6 0 0 0 1 3.6l1.2 1.2a9 9 0 0 1 6.3-2.5zM8.5 5.6c1.5 0 2.9.6 3.9 1.5l1.2-1.2a7.3 7.3 0 0 0-10.2 0l1.2 1.2c1-.9 2.4-1.5 3.9-1.5zM8.5 8.9c.6 0 1.2.2 1.6.6L8.5 11.1 6.9 9.5c.4-.4 1-.6 1.6-.6z"/></svg>
    <svg width="27" height="13" viewBox="0 0 27 13"><rect x=".5" y=".5" width="23" height="12" rx="3.6" fill="none" stroke="#fff" stroke-opacity=".4"/><rect x="2" y="2" width="20" height="9" rx="2.3" fill="#fff"/><path d="M25 4.3v4.4c.9-.3 1.5-1.2 1.5-2.2s-.6-1.9-1.5-2.2z" fill="#fff" fill-opacity=".45"/></svg>
  </span></div><div class="island"></div><div class="home-ind"></div>`;
}
const L = (h) => ({ top: 59, bar: 67, content: 123, tabTop: h - 72, contentBottom: h - 76, miniTop: h - 144 });

function topbar(y, title, { back = false, search = true, imp = true } = {}) {
  return `<div class="topbar" style="top:${y}px">
    ${back ? `<div class="circle-btn thin">${ic('chevLeft', 19, '#fff', 2.4)}</div><div class="title small">${title}</div>` : `<div class="title">${title}</div>`}
    ${search ? `<div class="circle-btn thin">${ic('search', 18, '#fff', 2.3)}</div>` : ''}
    ${imp ? `<div class="circle-btn thin">${ic('folderPlus', 21, '#fff', 1.8)}</div>` : ''}
  </div>`;
}
function tabbar(y, sel) {
  const tabs = [['home', 'house', T.home], ['plaza', 'sparkles', T.plaza], ['library', 'library', T.library]];
  return `<div class="tabbar" style="top:${y}px"><div class="tabcaps">
    ${tabs.map(([k, i, t]) => `<div class="tab ${sel === k ? 'on' : ''}">${ic(i, 22, sel === k ? PURPLE : '#fff')}<span>${t}</span></div>`).join('')}
    </div><div class="tabset">${ic('gear', 25, sel === 'settings' ? PURPLE : '#fff')}</div></div>`;
}
function mini(y, s, progress = 0.38, playing = true) {
  return `<div class="mini" style="top:${y}px">${cover(s.c, 46, 10)}
    <div style="flex:1;min-width:0;display:flex;flex-direction:column;gap:3px">
      <div style="font-size:15px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${s.t}</div>
      <div class="sec" style="font-size:12px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${s.a}</div></div>
    <div style="width:32px;display:grid;place-items:center">${ic('textPlus', 19, '#fff', 2.1)}</div>
    <div style="width:38px;display:grid;place-items:center">${ic(playing ? 'pause' : 'play', 22, '#fff')}</div>
    <div style="width:34px;display:grid;place-items:center">${ic('fwd', 20, '#fff')}</div>
    <div class="prog" style="width:${progress * 100}%"></div></div>`;
}
function bars() { return `<div class="bars"><i style="height:8px"></i><i style="height:14px"></i><i style="height:10px"></i></div>`; }
function trackRow(s, trail, current = false) {
  return `<div class="trow">${cover(s.c, 50, 14)}<div class="meta"><div class="t">${s.t}</div><div class="a">${s.a}</div></div>
    ${trail ? `<div class="trail">${trail}</div>` : ''}
    ${current ? bars() : ic('play', 12, 'rgba(235,235,245,.6)')}</div>`;
}

// ---------------------------------------------------------------- screens
function screenHome(w, h) {
  const l = L(h), cur = SONGS[0];
  const recent = [0, 1, 3, 2, 4].map((i) => SONGS[i]);
  const top = [0, 1, 2, 3, 4, 5].map((i) => SONGS[i]);
  return `<div class="dark-bg"></div>${chrome(w, h)}${topbar(l.bar, T.home)}
  <div class="content" style="top:${l.content}px;height:${l.contentBottom - l.content}px">
    <div style="padding:18px 18px 0;display:flex;flex-direction:column;gap:26px">
      <div class="section-h">${T.recent}</div>
      <div style="display:flex;gap:15px;margin-right:-18px">
        ${recent.map((s) => `<div style="width:142px;flex:none;display:flex;flex-direction:column;gap:9px">${cover(s.c, 142, 24)}
          <div style="font-size:15px;font-weight:700;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${s.t}</div>
          <div class="sec" style="font-size:12px;margin-top:-5px">${s.a}</div></div>`).join('')}
      </div>
      <div class="section-h">${T.top}</div>
      <div class="seg"><div class="on">${T.songTab}</div><div>${T.videoTab}</div></div>
      <div class="glass" style="border-radius:24px;padding:8px 18px">
        ${top.map((s, i) => `<div style="display:flex;align-items:center;gap:12px;padding:10px 0;margin:1.5px 0">
          <div class="sec mono" style="font-size:17px;font-weight:600;min-width:28px;text-align:right">${i + 1}</div>
          <div style="flex:1;min-width:0">${trackRow(s, `${s.n} ${T.plays}`, i === 0)}</div></div>`).join('')}
      </div>
    </div>
  </div>
  ${mini(l.miniTop, cur)}${tabbar(l.tabTop, 'home')}`;
}

// sel: the selected city on the globe; quiet: lit on the globe without an avatar bubble.
const PEOPLE = [
  { name: ['小鹿', 'Lulu'], city: ['杭州', 'Hangzhou'], lat: 30.27, lon: 120.15, song: 1, playing: true, sel: true, av: ['#ff9a9e', '#fad0c4'] },
  { name: ['Leo', 'Leo'], city: ['上海', 'Shanghai'], lat: 31.23, lon: 121.47, song: 3, playing: true, quiet: true, av: ['#a18cd1', '#fbc2eb'] },
  { name: ['阿柚', 'Yuzu'], city: ['成都', 'Chengdu'], lat: 30.66, lon: 104.06, song: 4, playing: true, av: ['#f6d365', '#fda085'] },
  { name: ['Mika', 'Mika'], city: ['东京', 'Tokyo'], lat: 35.68, lon: 139.69, song: 6, playing: true, av: ['#84fab0', '#8fd3f4'] },
  { name: ['晴天', 'Sunny'], city: ['北京', 'Beijing'], lat: 39.9, lon: 116.4, song: 2, playing: false, av: null },
  { name: ['风铃', 'Chime'], city: ['广州', 'Guangzhou'], lat: 23.13, lon: 113.26, song: 7, playing: true, quiet: true, av: ['#5ee7df', '#b490ca'] },
  { name: ['Nora', 'Nora'], city: ['新加坡', 'Singapore'], lat: 1.35, lon: 103.82, song: 8, playing: true, av: null },
  { name: ['Jun', 'Jun'], city: ['首尔', 'Seoul'], lat: 37.57, lon: 126.98, song: 5, playing: false, quiet: true, av: ['#30cfd0', '#330867'] },
  { name: ['阿哲', 'Jay'], city: ['台北', 'Taipei'], lat: 25.03, lon: 121.56, song: 0, playing: true, quiet: true, av: null },
  { name: ['老周', 'Zhou'], city: ['深圳', 'Shenzhen'], lat: 22.54, lon: 114.06, song: 2, playing: false, offline: true, av: null },
].map((p) => ({ ...p, name: p.name[ZH ? 0 : 1], city: p.city[ZH ? 0 : 1] }));
// Extra lit places without callouts (more of the 128 people online).
const DOTS = [[34.34, 108.94, 1], [30.59, 114.3, 1], [29.56, 106.55, 0], [25.04, 102.71, 1], [45.8, 126.5, 0], [13.75, 100.5, 1],
  [21.03, 105.85, 0], [36.07, 120.38, 1], [32.06, 118.8, 1], [28.23, 112.94, 0], [43.82, 125.32, 0], [14.6, 120.98, 1],
  [34.69, 135.5, 1], [22.32, 114.17, 1], [26.07, 119.3, 0], [38.04, 114.5, 0], [-6.2, 106.85, 1], [3.14, 101.69, 0],
  [36.65, 117.0, 1], [24.48, 118.09, 0], [43.06, 141.35, 0], [10.82, 106.63, 1], [47.9, 106.9, 0], [27.7, 85.3, 0]];

function avatarHTML(p, size) {
  const bg = p.av ? `linear-gradient(135deg,${p.av[0]},${p.av[1]})` : 'linear-gradient(135deg,#ff375f,#bf5af2)';
  return `<div style="width:${size}px;height:${size}px;border-radius:50%;background:${bg};display:grid;place-items:center;font-size:${size * 0.4}px;font-weight:700;color:#fff;flex:none;text-shadow:0 1px 2px rgba(0,0,0,.25)">${p.name.slice(0, 1)}</div>`;
}

function screenPlaza(w, h) {
  const l = L(h), gs = w - 32;
  const rows = [PEOPLE[0], PEOPLE[1], PEOPLE[2], PEOPLE[3]];
  return `<div class="dark-bg"></div>${chrome(w, h)}${topbar(l.bar, T.plaza, { search: false })}
  <div class="content" style="top:${l.content}px;height:${l.contentBottom - l.content}px">
    <div style="padding:10px 16px 0;display:flex;flex-direction:column;gap:16px">
      <div style="display:flex;justify-content:flex-end;align-items:center;gap:10px;height:28px">
        ${ic('person', 22, PURPLE, 1.7)}
        <div class="material" style="display:flex;align-items:center;gap:6px;padding:7px 10px;border-radius:20px;font-size:11px;font-weight:600">
          <span style="width:7px;height:7px;border-radius:50%;background:#30D158"></span>${T.online}</div>
      </div>
      <div class="material" style="height:42px;border-radius:15px;display:flex;align-items:center;gap:9px;padding:0 14px">
        ${ic('search', 17, 'rgba(235,235,245,.6)', 2.3)}<span class="ter" style="font-size:17px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${T.plazaSearch}</span></div>
      <div style="position:relative;width:${gs}px;height:${gs}px;border-radius:24px;background:#141414;border:1px solid rgba(255,255,255,.06);overflow:hidden">
        <div style="position:absolute;inset:18px;border-radius:50%;background:rgba(255,255,255,.06);box-shadow:0 0 22px rgba(255,255,255,.12)"></div>
        <div data-globe style="position:absolute;inset:18px"></div>
        <div class="material" style="position:absolute;top:12px;right:12px;border-radius:12px;width:34px;display:flex;flex-direction:column;align-items:center">
          <div style="height:34px;display:grid;place-items:center;color:${PURPLE}">${ic('plus', 15, PURPLE, 2.4)}</div>
          <div style="width:20px;height:1px;background:rgba(255,255,255,.18)"></div>
          <div style="height:34px;display:grid;place-items:center">${ic('minus', 15, 'rgba(255,255,255,.3)', 2.4)}</div></div>
        <div class="material" style="position:absolute;left:12px;bottom:12px;display:flex;align-items:center;gap:6px;padding:7px 10px;border-radius:20px">
          <span style="width:7px;height:7px;border-radius:50%;background:${PURPLE}"></span>
          <span style="font-size:12px;font-weight:600">${PEOPLE[0].city}</span><span class="sec" style="font-size:11px">${T.people(3)}</span>
          ${ic('xmark', 10, '#fff', 3)}</div>
      </div>
      <div class="material" style="border-radius:22px;padding:15px;display:flex;flex-direction:column;gap:10px">
        <div style="display:flex;align-items:center;gap:8px">
          <div style="font-size:17px;font-weight:600;flex:1">${T.onlineUsers}</div>
          <div style="display:flex;align-items:center;gap:4px;font-size:12px;font-weight:600;color:${PURPLE};background:rgba(191,90,242,.14);padding:5px 9px;border-radius:20px">${ic('shuffle', 12, PURPLE, 2.4)}${T.shuffle}</div>
          <div class="sec mono" style="font-size:12px">128</div>
        </div>
        ${rows.map((p, k) => {
          const s = SONGS[p.song];
          const btn = k === 0
            ? `<div style="min-width:44px;height:30px;padding:0 10px;border-radius:20px;background:rgba(191,90,242,.24);display:flex;align-items:flex-end;justify-content:center;gap:2.5px;padding-bottom:7.5px">${[11, 6, 15, 9].map((v) => `<i style="display:block;width:3px;height:${v}px;border-radius:2px;background:${PURPLE}"></i>`).join('')}</div>`
            : `<div style="height:30px;padding:0 10px;border-radius:20px;background:rgba(191,90,242,.16);display:flex;align-items:center;gap:4px;font-size:12px;font-weight:700">${ic('play', 11, '#fff')}${T.listen}</div>`;
          return `<div style="display:flex;align-items:center;gap:11px;padding:10px;border-radius:14px;background:rgba(255,255,255,.035)">
            <div style="position:relative">${avatarHTML(p, 38)}<span style="position:absolute;right:-1px;bottom:-1px;width:10px;height:10px;border-radius:50%;background:#30D158;border:2px solid #000"></span></div>
            <div style="flex:1;min-width:0;display:flex;flex-direction:column;gap:3px">
              <div style="display:flex;gap:5px;align-items:baseline"><span style="font-size:15px;font-weight:600">${p.name}</span><span class="sec" style="font-size:11px">${p.city}</span></div>
              <div class="sec" style="font-size:12px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${s.t} · ${s.a}</div></div>
            ${btn}${ic('down', 22, BLUE, 1.7)}<span style="width:20px;display:grid;place-items:center">${ic('ellipsis', 16, 'rgba(235,235,245,.6)')}</span></div>`;
        }).join('')}
      </div>
    </div>
  </div>${tabbar(l.tabTop, 'plaza')}`;
}

function drawGlobes(root) {
  root.querySelectorAll('[data-globe]').forEach((el) => {
    const size = el.clientWidth, dpr = 3;
    const cv = document.createElement('canvas');
    cv.width = cv.height = size * dpr; cv.style.width = cv.style.height = size + 'px';
    el.appendChild(cv);
    const ctx = cv.getContext('2d'); ctx.scale(dpr, dpr);
    const R = size / 2.2 * 2 / 2; // orthographicScale 1.1 → sphere diameter = view / 1.1
    const rad = size / 1.1 / 2;
    const proj = d3.geoOrthographic().rotate([-114, -24]).scale(rad).translate([size / 2, size / 2]).clipAngle(90);
    const path = d3.geoPath(proj, ctx);
    // ocean
    ctx.beginPath(); path({ type: 'Sphere' }); ctx.fillStyle = 'rgb(33,33,33)'; ctx.fill();
    // land (rings fixed to d3's winding)
    ctx.fillStyle = 'rgb(69,69,69)';
    for (const ring of LAND) {
      let poly = { type: 'Polygon', coordinates: [ring] };
      if (d3.geoArea(poly) > 2 * Math.PI) poly = { type: 'Polygon', coordinates: [ring.slice().reverse()] };
      ctx.beginPath(); path(poly); ctx.fill();
    }
    // SceneKit lighting: ambient + a directional light from the upper left
    const sh = ctx.createRadialGradient(size * 0.36, size * 0.3, rad * 0.1, size / 2, size / 2, rad * 1.05);
    sh.addColorStop(0, 'rgba(255,255,255,.09)'); sh.addColorStop(0.6, 'rgba(255,255,255,0)'); sh.addColorStop(1, 'rgba(0,0,0,.35)');
    ctx.beginPath(); path({ type: 'Sphere' }); ctx.fillStyle = sh; ctx.fill();

    const visible = (lon, lat) => d3.geoDistance([lon, lat], [114, 24]) < Math.PI / 2 - 0.08;
    const dot = (lon, lat, color, glow, sel) => {
      const [x, y] = proj([lon, lat]);
      if (glow) { const g = ctx.createRadialGradient(x, y, 0, x, y, 13); g.addColorStop(0, color.replace('1)', '.55)')); g.addColorStop(1, color.replace('1)', '0)')); ctx.fillStyle = g; ctx.beginPath(); ctx.arc(x, y, 13, 0, 7); ctx.fill(); }
      ctx.beginPath(); ctx.arc(x, y, sel ? 4.6 : 3.4, 0, 7); ctx.fillStyle = color; ctx.fill();
      if (sel) { ctx.lineWidth = 1.5; ctx.strokeStyle = 'rgba(230,158,255,1)'; ctx.beginPath(); ctx.arc(x, y, 8, 0, 7); ctx.stroke(); }
    };
    const LIT = 'rgba(158,128,255,1)', PLAY = 'rgba(199,102,255,1)', OFF = 'rgba(128,128,128,1)';
    for (const [lat, lon, on] of DOTS) if (visible(lon, lat)) dot(lon, lat, on ? LIT : OFF, on, false);
    for (const p of PEOPLE) if (visible(p.lon, p.lat)) dot(p.lon, p.lat, p.offline ? OFF : (p.playing ? PLAY : LIT), !p.offline, p.sel);
    // collapsed callouts (zoom < 1.8): an avatar bubble above each online place
    for (const p of PEOPLE) {
      if (p.offline || p.quiet || !visible(p.lon, p.lat)) continue;
      const [x, y] = proj([p.lon, p.lat]);
      const b = document.createElement('div');
      b.style.cssText = `position:absolute;left:${x - 19}px;top:${y - 48}px;width:38px;height:38px;border-radius:19px;background:rgba(41,41,41,.94);box-shadow:0 2px 6px rgba(0,0,0,.18);display:grid;place-items:center;${p.sel ? 'outline:1.5px solid ' + PURPLE + ';' : ''}`;
      b.innerHTML = p.av ? avatarHTML(p, 30) : `<div style="width:30px;height:30px;border-radius:50%;background:${PURPLE};display:grid;place-items:center;font-size:13px;font-weight:700">${p.name.slice(0, 1)}</div>`;
      el.appendChild(b);
    }
  });
}

function sheetFrame(w, h, inner, title, chevColor = BLUE) {
  // Page sheet over a dimmed, slightly shrunken Home screen.
  return `<div style="position:absolute;inset:0;background:#000"></div>
  <div style="position:absolute;left:12px;right:12px;top:47px;height:40px;border-radius:12px 12px 0 0;background:rgb(16,14,26);opacity:.75"></div>
  <div style="position:absolute;left:0;right:0;top:57px;bottom:0;border-radius:38px 38px 0 0;overflow:hidden">
    <div class="dark-bg"></div>
    <div style="position:absolute;top:5px;left:50%;transform:translateX(-50%);width:36px;height:5px;border-radius:3px;background:rgba(255,255,255,.3)"></div>
    <div style="position:absolute;top:0;left:0;right:0;height:56px;display:flex;align-items:center;justify-content:center;font-size:17px;font-weight:600">
      <div style="position:absolute;left:18px;top:17px">${ic('chevDown', 22, chevColor, 2.4)}</div>${title}</div>
    ${inner}
  </div>${chrome(w, h)}`;
}

function nowPlayingBody(w, h, lyrics) {
  const s = SONGS[0];
  const top = 57, navH = 56, avail = h - top - navH;
  const content = 310 + 78 + 52 + 48 + 26 * 5;
  const y0 = navH + Math.max(8, (avail - content) / 2) + 26;
  const pages = `<div style="position:absolute;bottom:4px;left:50%;transform:translateX(-50%);display:flex;gap:8px">
    <i style="width:7px;height:7px;border-radius:50%;background:${lyrics ? 'rgba(255,255,255,.3)' : '#fff'}"></i>
    <i style="width:7px;height:7px;border-radius:50%;background:${lyrics ? '#fff' : 'rgba(255,255,255,.3)'}"></i></div>`;
  const art = `<div style="position:absolute;inset:0;display:grid;place-items:center"><div style="transform:rotate(-8deg)">${cover(s.c, 282, 30)}</div></div>`;
  const active = 4;
  const lyr = `<div style="position:absolute;inset:0 24px;overflow:hidden;-webkit-mask-image:linear-gradient(transparent,#000 30%,#000 70%,transparent)">
    <div style="position:absolute;left:0;right:0;top:${155 - 15 - active * 44}px;display:flex;flex-direction:column;gap:18px;align-items:center;text-align:center">
    ${LYRICS.map((t, i) => i === active
      ? `<div style="font-size:22px;font-weight:700;transform:scale(1.04);height:26px;line-height:26px;white-space:nowrap">${t}</div>`
      : `<div class="sec" style="font-size:17px;transform:scale(.92);height:26px;line-height:26px;white-space:nowrap">${t}</div>`).join('')}
    </div></div>`;
  const t1 = 1 * 60 + 36, total = 4 * 60 + 12, pct = t1 / total;
  return `<div style="position:absolute;left:0;right:0;top:${y0}px">
    <div style="position:relative;height:310px">${lyrics ? lyr : art}${pages}</div>
    <div style="margin-top:26px;text-align:center;display:flex;flex-direction:column;gap:7px;padding:0 16px">
      <div style="font-size:22px;font-weight:700">${s.t}</div><div class="sec" style="font-size:17px">${s.a}</div>
      <div class="ter" style="font-size:12px">${s.al}</div></div>
    <div style="margin:26px 26px 0">
      <div style="position:relative;height:28px"><div style="position:absolute;left:0;right:0;top:12px;height:4px;border-radius:2px;background:rgba(255,255,255,.22)"></div>
        <div style="position:absolute;left:0;width:${pct * 100}%;top:12px;height:4px;border-radius:2px;background:#fff"></div>
        <div style="position:absolute;left:calc(${pct * 100}% - 14px);top:0;width:28px;height:28px;border-radius:50%;background:#fff;box-shadow:0 2px 8px rgba(0,0,0,.3)"></div></div>
      <div class="sec mono" style="display:flex;justify-content:space-between;font-size:12px;margin-top:6px"><span>1:36</span><span>4:12</span></div></div>
    <div style="margin-top:26px;display:flex;justify-content:center;align-items:center;gap:16px">
      <div style="width:44px;height:48px;display:grid;place-items:center">${ic('shuffle', 20, PURPLE, 2)}</div>
      <div style="width:48px;height:48px;display:grid;place-items:center">${ic('back', 28, '#fff')}</div>
      <div style="width:48px;height:48px;display:grid;place-items:center">${ic('pause', 28, '#fff')}</div>
      <div style="width:48px;height:48px;display:grid;place-items:center">${ic('fwd', 28, '#fff')}</div>
      <div style="width:44px;height:48px;display:grid;place-items:center">${ic('repeat', 20, '#fff', 2)}</div>
    </div></div>`;
}
const screenNow = (w, h) => sheetFrame(w, h, nowPlayingBody(w, h, false), T.nowPlaying);
const screenLyrics = (w, h) => sheetFrame(w, h, nowPlayingBody(w, h, true), T.nowPlaying);

function screenSongs(w, h) {
  const l = L(h), top = l.content + 16;
  const order = SONGS.slice().sort((a, b) => a.t.localeCompare(b.t, ZH ? 'zh-Hans-CN' : 'en'));
  return `<div class="dark-bg"></div>${chrome(w, h)}${topbar(l.bar, T.librarySongs, { back: true })}
  <div class="content" style="top:${top}px;height:${l.contentBottom - top}px">
    <div class="material" style="padding:8px 16px;background:rgba(255,255,255,.05)"><div class="seg"><div class="on">${T.songTab}</div><div>${T.videoTab}</div></div></div>
    <div style="display:flex;justify-content:flex-end;padding:5px 18px;font-size:12px;font-weight:600;color:${PURPLE};gap:5px;align-items:center">${ic('sort', 14, PURPLE, 2.2)}${T.sortTitle}</div>
    <div style="padding:0 14px;display:flex;flex-direction:column;gap:3px">
      ${order.map((s) => `<div class="glass" style="border-radius:18px;padding:10px 14px;display:flex;align-items:center;gap:10px">
        <div style="flex:1;min-width:0">${trackRow(s, s.d, s.c === 0)}</div>
        <div style="width:34px;height:40px;display:grid;place-items:center">${ic('ellipsis', 22, 'rgba(235,235,245,.6)')}</div></div>`).join('')}
    </div>
  </div>${mini(l.miniTop, SONGS[0], 0.52)}${tabbar(l.tabTop, 'library')}`;
}

function screenLibrary(w, h) {
  const l = L(h);
  const items = [['noteList', T.playlists], ['mic', T.artists], ['note', T.librarySongs], ['wave', T.recognize]];
  const pl = ZH ? ['深夜循环', '通勤路上', '周末慢时光', '运动燃脂'] : ['Late Night Loop', 'Commute', 'Slow Weekend', 'Workout'];
  return `<div class="dark-bg"></div>${chrome(w, h)}${topbar(l.bar, T.library)}
  <div class="content" style="top:${l.content}px;height:${l.contentBottom - l.content}px">
    <div style="padding-top:2px">${items.map(([i, t]) => `<div style="display:flex;align-items:center;gap:16px;padding:0 14px 0 18px">
      <div style="width:34px;display:grid;place-items:center">${ic(i, 26, PURPLE, 1.8)}</div>
      <div style="flex:1"><div style="height:52px;display:flex;align-items:center;justify-content:space-between;font-size:20px">${t}<span style="padding-right:6px">${ic('chevRight', 15, 'rgba(255,255,255,.35)', 2.6)}</span></div>
      <div style="height:.5px;background:rgba(255,255,255,.16)"></div></div></div>`).join('')}</div>
    <div style="padding:30px 18px 0"><div class="section-h">${T.playlists}</div>
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:15px;margin-top:14px">
      ${pl.map((n, k) => `<div>${cover([0, 3, 5, 7][k], (w - 51) / 2, 24)}<div style="font-size:15px;font-weight:700;margin-top:9px">${n}</div>
        <div class="sec" style="font-size:12px;margin-top:3px">${[24, 18, 31, 15][k]} ${T.tracks}</div></div>`).join('')}</div></div>
  </div>${mini(l.miniTop, SONGS[1], 0.21)}${tabbar(l.tabTop, 'library')}`;
}

function screenRecognize(w, h) {
  const rings = [[1.25, 0.5], [1.65, 0.3], [2.05, 0.1]];
  const cy = h * 0.43;
  return `<div class="dark-bg"></div>${chrome(w, h)}
  <div style="position:absolute;top:59px;left:0;right:0;height:44px;display:flex;align-items:center;justify-content:center;font-size:17px;font-weight:600">
    <div style="position:absolute;left:18px;top:11px">${ic('chevDown', 22, PURPLE, 2.4)}</div>${T.recognize}</div>
  <div style="position:absolute;left:50%;top:${cy}px;width:0;height:0">
    ${rings.map(([s, o], k) => `<div style="position:absolute;left:-65px;top:-65px;width:130px;height:130px;border-radius:50%;border:2px solid rgba(191,90,242,${0.45 - k * 0.1});transform:scale(${s});opacity:${o + 0.2}"></div>`).join('')}
    <div class="material" style="position:absolute;left:-63px;top:-63px;width:126px;height:126px;border-radius:50%;display:grid;place-items:center;box-shadow:0 0 60px rgba(191,90,242,.45);background:rgba(255,255,255,.09)">${ic('wave', 54, PURPLE)}</div>
  </div>
  <div style="position:absolute;left:0;right:0;top:${cy + 140 + 34}px;text-align:center;font-size:20px;font-weight:700">${T.recognizing}</div>
  <div style="position:absolute;left:38px;right:38px;top:${cy + 140 + 34 + 25 + 34}px;height:52px;border-radius:14px;background:${PURPLE};display:flex;align-items:center;justify-content:center;gap:8px;font-size:17px;font-weight:600">${ic('stop', 17, '#fff')}${T.stop}</div>`;
}

// Home with the search bar open and results over it (RootView.searchBar / searchResults).
const VIDEOS = ZH ? [{ t: '午夜极光（现场版）' }] : [{ t: 'Midnight Aurora (Live)' }, { t: 'Neon Drift (Music Video)' }];
function screenSearch(w, h) {
  const l = L(h), shift = 54, query = ZH ? '午夜' : 'night';
  const tracks = ZH ? [SONGS[0]] : [SONGS[0], SONGS[3], SONGS[7]];
  const artists = ZH ? ['午夜飞行'] : ['Night Owls Club'];
  const playlists = ZH ? ['午夜循环'] : ['Late Night Loop'];
  const row = (icon, text, trail = '') => `<div style="display:flex;align-items:center;gap:12px;padding:10px 0;font-size:17px">
    ${ic(icon, 22, PURPLE, 1.8)}<span style="flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${text}</span>${trail}</div>`;
  return `<div class="dark-bg"></div>${chrome(w, h)}${topbar(l.bar, T.home)}
  <div class="glass" style="position:absolute;left:16px;right:16px;top:${l.content}px;height:44px;border-radius:16px;display:flex;align-items:center;gap:10px;padding:0 15px;z-index:20">
    ${ic('search', 18, 'rgba(235,235,245,.6)', 2.3)}<span style="flex:1;font-size:17px">${query}<i style="display:inline-block;width:2px;height:21px;background:${PURPLE};vertical-align:-4px;margin-left:1px;border-radius:1px"></i></span>
    ${ic('xcircle', 18, 'rgba(235,235,245,.6)')}</div>
  <div class="content" style="top:${l.content + shift}px;height:${l.contentBottom - l.content - shift}px;opacity:.35">
    <div style="padding:18px 18px 0;display:flex;flex-direction:column;gap:26px">
      <div class="section-h">${T.recent}</div>
      <div style="display:flex;gap:15px;margin-right:-18px">
        ${[0, 1, 3].map((i) => SONGS[i]).map((s) => `<div style="width:142px;flex:none">${cover(s.c, 142, 24)}</div>`).join('')}</div>
      <div class="section-h">${T.top}</div>
      <div class="glass" style="border-radius:24px;padding:8px 18px">${[1, 2, 3, 4, 5].map((i) => `<div style="padding:10px 0">${trackRow(SONGS[i], '')}</div>`).join('')}</div>
    </div>
  </div>
  <div class="glass" style="position:absolute;left:16px;right:16px;top:${l.top + 124}px;border-radius:24px;padding:12px 18px;z-index:22;background:rgba(26,26,40,.97);display:flex;flex-direction:column;gap:3px">
    ${tracks.map((s) => `<div style="padding:10px 0">${trackRow(s, '', s.c === 0)}</div>`).join('')}
    ${artists.map((n) => row('personCircle', n)).join('')}
    ${playlists.map((n) => row('stack', n)).join('')}
    ${VIDEOS.map((v) => row('playRect', v.t, `<span class="sec" style="font-size:12px">${T.video}</span>`)).join('')}
  </div>
  ${mini(l.miniTop, SONGS[0], 0.44)}${tabbar(l.tabTop, 'home')}`;
}

const SCREENS = { home: screenHome, plaza: screenPlaza, now: screenNow, lyrics: screenLyrics, songs: screenSongs, library: screenLibrary, recognize: screenRecognize, search: screenSearch };

// ---------------------------------------------------------------- promo slides
const SLIDES = [
  { s: 'home', hue: ['#2fd6c8', '#8b5cf6'],
    zh: ['你的本地音乐', '值得更好的播放器', '导入即播放 · 无广告 · 无需注册'],
    en: ['Your music,', 'beautifully played', 'Import & play · No ads · No sign-up'] },
  { s: 'plaza', hue: ['#8b5cf6', '#3b82f6'],
    zh: ['Candy 广场', '此刻世界在听什么', '在地球上点亮你的城市，分享正在听的歌'],
    en: ['Candy Plaza', 'See what the world hears', 'Light up your city and share what you play'] },
  { s: 'now', hue: ['#d946ef', '#2563eb'],
    zh: ['沉浸式播放', '每一首都是主角', '旋转封面 · 随机 / 单曲循环 · 后台播放'],
    en: ['Immersive', 'Now Playing', 'Spinning artwork · Shuffle & repeat · Background audio'] },
  { s: 'lyrics', hue: ['#14b8a6', '#a855f7'],
    zh: ['逐行滚动', '同步歌词', '内嵌歌词与 LRC 一键导入，拖动歌词即可跳转'],
    en: ['Synced lyrics,', 'line by line', 'Embedded lyrics & LRC files · Drag to seek'] },
  { s: 'search', hue: ['#22d3ee', '#8b5cf6'],
    zh: ['一搜即达', '秒找想听的歌', '歌曲、艺人、歌单和视频一起搜'],
    en: ['Find any song', 'in a second', 'Search songs, artists, playlists and videos'] },
  { s: 'songs', hue: ['#3b82f6', '#22d3ee'],
    zh: ['主流格式全支持', '导入就能播', 'MP3 · FLAC · WAV · M4A · AAC · 本地视频'],
    en: ['Every format,', 'one tap away', 'MP3 · FLAC · WAV · M4A · AAC · local video'] },
  { s: 'recognize', hue: ['#a855f7', '#ec4899'],
    zh: ['听歌识曲', '好歌不再错过', '靠近音乐，一键识别身边正在播放的歌'],
    en: ['Recognize', 'any song nearby', 'Hold up your phone to identify what is playing'] },
];

function promo(idx) {
  const sl = SLIDES[idx - 1], k = Math.min(VW / 430, VH / 932);
  const [l1, l2, sub] = sl[LANG];
  const r = rng(idx * 97);
  let st = ''; for (let i = 0; i < 70; i++) st += `<circle cx="${(r() * 430).toFixed(1)}" cy="${(r() * 932).toFixed(1)}" r="${(0.4 + r() * 1.1).toFixed(2)}" fill="#fff" opacity="${(0.15 + r() * 0.6).toFixed(2)}"/>`;
  const ph = { w: 322, top: 236 }, inner = ph.w - 22, sc = inner / 430;
  const h1 = ZH ? 36 : 35;
  return `<div class="promo" style="width:${VW}px;height:${VH}px">
    <div class="bg" style="background:
      radial-gradient(520px 420px at 0% 0%, ${sl.hue[0]}55, transparent 70%),
      radial-gradient(560px 520px at 100% 70%, ${sl.hue[1]}55, transparent 70%),
      radial-gradient(400px 300px at 50% 100%, ${sl.hue[0]}33, transparent 70%),
      linear-gradient(180deg, #070a1f, #0a0d2a 50%, #060818)"></div>
    <div style="position:absolute;left:50%;top:0;width:430px;height:932px;transform:translateX(-50%) scale(${k});transform-origin:50% 0">
      <svg class="stars" width="430" height="932">${st}
        <defs><linearGradient id="rib" x1="0" x2="1"><stop offset="0" stop-color="${sl.hue[0]}"/><stop offset="1" stop-color="${sl.hue[1]}"/></linearGradient><filter id="rb" filterUnits="userSpaceOnUse" x="-200" y="-200" width="830" height="1332"><feGaussianBlur stdDeviation="22"/></filter></defs>
        <path d="M-60 ${300 + idx * 20} C 80 ${200 + idx * 10}, 220 ${420 - idx * 8}, 500 ${260 + idx * 15}" stroke="url(#rib)" stroke-width="70" fill="none" opacity=".35" filter="url(#rb)"/></svg>
      <div class="copy" style="top:58px">
        <div class="kicker"><img src="icon.png">AURU MUSIC</div>
        <h1 style="font-size:${h1}px">${l1}<br><em>${l2}</em></h1>
        <p class="sub" style="font-size:15px">${sub}</p>
      </div>
      <div class="phone" style="left:${(430 - ph.w) / 2}px;top:${ph.top}px;width:${ph.w}px">
        <div class="inner" style="width:${inner}px;height:${932 * sc}px">
          <div class="screen" style="transform:scale(${sc})">${SCREENS[sl.s](430, 932)}</div>
        </div>
      </div>
    </div>
  </div>`;
}

// ---------------------------------------------------------------- App Store creative assets (iOS 27+)
// Product page header: 21:9, 3840×1646 (1920×823 CSS), art safe area 1646×661 at (1097, 493).
//   Only drawn inside the product page preview; no header file is exported.
// Search result: 3:2, 1920×1280 CSS, exported @1x (1920×1280) and @2x (3840×2560);
//   art safe area at 3840×2560: 2168×1030 at (836, 765).
// Universal: 16:9, 5244×2950 (2622×1475 CSS @2x), art safe area 1402×962 at (1921, 660); one image
//   for both the header and the search result.
// The focal content stays inside the safe area; the rest is background that may be cropped.
// ?guides=1 draws the safe area.
const CREATIVE = {
  header: { w: 1920, h: 823, safe: [548.5, 246.5, 823, 330.5] },
  search: { w: 1920, h: 1280, safe: [418, 382.5, 1084, 515] },
  universal: { w: 2622, h: 1475, safe: [960.5, 330, 701, 481] },
};
const GUIDES = Q.get('guides') === '1';

function auroraBackdrop(w, h, seed, hue = ['#2fd6c8', '#c46bff']) {
  const r = rng(seed);
  let st = ''; for (let i = 0; i < Math.round(w * h / 9000); i++) st += `<circle cx="${(r() * w).toFixed(1)}" cy="${(r() * h).toFixed(1)}" r="${(0.5 + r() * 1.3).toFixed(2)}" fill="#fff" opacity="${(0.12 + r() * 0.55).toFixed(2)}"/>`;
  return `<div style="position:absolute;inset:0;background:
      radial-gradient(${w * 0.32}px ${h * 0.55}px at 50% 46%, ${hue[1]}3a, transparent 70%),
      radial-gradient(${w * 0.4}px ${h * 0.7}px at 8% 20%, ${hue[0]}40, transparent 70%),
      radial-gradient(${w * 0.4}px ${h * 0.7}px at 92% 85%, ${hue[1]}48, transparent 70%),
      linear-gradient(180deg, #070a1f, #0a0d2a 50%, #060818)"></div>
    <svg style="position:absolute;inset:0" width="${w}" height="${h}">${st}
      <defs><linearGradient id="cr-rib" x1="0" x2="1"><stop offset="0" stop-color="#3ff2d3"/><stop offset=".5" stop-color="#5a8bff"/><stop offset="1" stop-color="#c46bff"/></linearGradient>
      <filter id="cr-b" filterUnits="userSpaceOnUse" x="-400" y="-400" width="${w + 800}" height="${h + 800}"><feGaussianBlur stdDeviation="${h * 0.045}"/></filter>
      <filter id="cr-b2" filterUnits="userSpaceOnUse" x="-400" y="-400" width="${w + 800}" height="${h + 800}"><feGaussianBlur stdDeviation="${h * 0.006}"/></filter></defs>
      <path d="M${-w * 0.05} ${h * 0.78} C ${w * 0.22} ${h * 0.42}, ${w * 0.38} ${h * 1.02}, ${w * 0.6} ${h * 0.6} S ${w * 0.9} ${h * 0.12}, ${w * 1.05} ${h * 0.3}" stroke="url(#cr-rib)" stroke-width="${h * 0.16}" fill="none" opacity=".42" filter="url(#cr-b)"/>
      <path d="M${-w * 0.05} ${h * 0.86} C ${w * 0.24} ${h * 0.52}, ${w * 0.4} ${h * 1.1}, ${w * 0.62} ${h * 0.7} S ${w * 0.92} ${h * 0.24}, ${w * 1.05} ${h * 0.4}" stroke="url(#cr-rib)" stroke-width="${h * 0.006}" fill="none" opacity=".55" filter="url(#cr-b2)"/>
    </svg>`;
}

function guides(c) {
  if (!GUIDES) return '';
  const [x, y, w, h] = c.safe;
  return `<div style="position:absolute;left:${x}px;top:${y}px;width:${w}px;height:${h}px;outline:3px dashed #ff3b30;z-index:99"></div>`;
}

// An iPhone mockup of the given app screen; width is the outer frame width in CSS px.
function phoneMock(screen, { x, y, width, rot = 0, z = 4, shadow = 1 }) {
  const k = width / 322, inner = 300, sc = inner / 430;
  return `<div style="position:absolute;left:${x}px;top:${y}px;width:322px;transform:rotate(${rot}deg) scale(${k});transform-origin:0 0;z-index:${z}">
    <div class="phone" style="position:relative;width:322px;${shadow ? '' : 'box-shadow:none'}"><div class="inner" style="width:${inner}px;height:${932 * sc}px">
      <div class="screen" style="transform:scale(${sc})">${SCREENS[screen](430, 932)}</div></div></div></div>`;
}

function floatingCover(i, x, y, size, rot, blur = 0, opacity = 1) {
  return `<div style="position:absolute;left:${x}px;top:${y}px;transform:rotate(${rot}deg);filter:${blur ? `blur(${blur}px)` : 'none'};opacity:${opacity}">${cover(i, size, size * 0.17)}</div>`;
}

// Header: one idea (the brand over the aurora), floating album art as background.
function creativeHeader() {
  const c = CREATIVE.header, [sx, sy, sw, sh] = c.safe;
  const covers = [
    [0, 70, 120, 230, -12, 0, 1], [3, 300, 470, 190, 9, 0, 0.95], [7, 30, 560, 150, 14, 3, 0.55],
    [1, 1640, 90, 230, 11, 0, 1], [5, 1400, 480, 190, -8, 0, 0.95], [2, 1760, 520, 160, -14, 3, 0.55],
  ].map((a) => floatingCover(...a)).join('');
  return `<div class="creative" style="width:${c.w}px;height:${c.h}px">
    ${auroraBackdrop(c.w, c.h, 21)}${covers}
    <div style="position:absolute;left:${sx}px;top:${sy}px;width:${sw}px;height:${sh}px;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;z-index:5">
      <div class="wordmark" style="font-size:118px">AURU MUSIC</div>
      <div class="tagline" style="font-size:38px;margin-top:14px">${ZH ? '你的音乐，值得更好的播放' : 'Your music, beautifully played'}</div>
    </div>${guides(c)}</div>`;
}

// Search result / universal asset: the app shown the way the product page shows it — the marketing
// screenshots side by side on the header's aurora. The middle screenshot is the focal point and sits
// on the safe area's centre; the outer two may be cropped on wider layouts.
function creativeCards(kind) {
  const c = CREATIVE[kind], [sx, sy, sw, sh] = c.safe;
  const cx = sx + sw / 2, cy = sy + sh / 2;
  const cardH = kind === 'universal' ? 1110 : 1100, cardW = cardH * 1290 / 2796, gap = cardW * 0.1;
  const top = kind === 'universal' ? Math.max(24, cy - cardH / 2) : (c.h - cardH) / 2;
  const files = ['02-plaza.png', '01-home.png', '03-now-playing.png'];
  const cards = files.map((f, i) => {
    const x = cx - cardW / 2 + (i - 1) * (cardW + gap);
    return `<img src="../output/promo/${f}" style="position:absolute;left:${x}px;top:${top}px;width:${cardW}px;height:${cardH}px;border-radius:${cardW * 0.075}px;z-index:${i === 1 ? 5 : 4};box-shadow:0 30px 80px rgba(0,0,0,.5), 0 0 0 1.5px rgba(255,255,255,.12)">`;
  }).join('');
  return `<div class="creative" style="width:${c.w}px;height:${c.h}px">
    ${auroraBackdrop(c.w, c.h, 21)}
    <div style="position:absolute;left:${cx - cardW * 1.2}px;top:${top + cardH * 0.1}px;width:${cardW * 2.4}px;height:${cardH * 0.8}px;border-radius:50%;background:radial-gradient(closest-side, rgba(170,120,255,.35), transparent);filter:blur(30px)"></div>
    ${cards}${guides(c)}</div>`;
}

// ---------------------------------------------------------------- App Store previews (01.jpeg / 02.jpeg layouts)
// How the two creative assets sit on the App Store in iOS 27, drawn after Apple's App Store Connect
// prototypes. Approximate: App Store Connect's Preview tool is the reference for the exact crop.
const STORE = {
  name: 'AURU MUSIC', subtitle: 'FLAC, Synced Lyrics, No Ads', developer: 'FEI LI', age: '12+',
  blue: '#0A7AFF', gray: '#8E8E93', fill: '#EDEDF0',
};
const STORE_ICONS = {
  today: '<rect x="5" y="2.5" width="14" height="19" rx="2.6" fill="none" stroke="currentColor" stroke-width="2"/><rect x="8" y="10" width="8" height="8" rx="1"/><rect x="8" y="6" width="8" height="2" rx="1"/>',
  games: '<path d="M14.5 3.2c2.6-.9 5-.9 6.3-.6.3 1.3.3 3.7-.6 6.3-.8 2.2-2.6 4.4-5.2 6.2l.4 3.3c0 .3-.1.6-.3.8l-2.6 2.1c-.4.3-1 .1-1.1-.4l-.6-3.2-3.9-3.9-3.2-.6c-.5-.1-.7-.7-.4-1.1l2.1-2.6c.2-.2.5-.3.8-.3l3.3.4c1.8-2.6 4-4.4 6.2-5.2zM16 6.2a1.8 1.8 0 1 0 0 3.6 1.8 1.8 0 0 0 0-3.6zM5.3 15.9c.9-.3 1.9 0 2.5.7.6.6.9 1.6.6 2.5-.5 1.5-3.6 2.4-4.4 2.4 0-.8.9-3.9 2.4-4.4z"/>',
  apps: '<path d="M12 2.5 22 7.3 12 12.1 2 7.3z"/><path d="M4.2 11.2 12 14.9l7.8-3.7L22 12.3 12 17.1 2 12.3z"/><path d="M4.2 16.1 12 19.8l7.8-3.7 2.2 1.1L12 22 2 17.2z"/>',
  arcade: '<circle cx="12" cy="5.5" r="3.2"/><rect x="11" y="7.5" width="2" height="7" rx="1"/><path d="M2.5 15.2c0-1.1 4.2-2.2 9.5-2.2s9.5 1.1 9.5 2.2v2.6c0 1.2-4.2 2.4-9.5 2.4S2.5 19 2.5 17.8z"/><ellipse cx="6.3" cy="15.6" rx="1.4" ry=".7" fill="#fff"/>',
  search: '<path d="M10.5 3.5a7 7 0 1 1 0 14 7 7 0 0 1 0-14zM15.6 15.6 21 21" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"/>',
  share: '<path d="M12 3v11M8 6.8 12 3l4 3.8" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/><path d="M8.5 9.5H7a2 2 0 0 0-2 2V19a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-7.5a2 2 0 0 0-2-2h-1.5" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>',
  back: '<path d="M15 4.5 7.5 12l7.5 7.5" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>',
  close: '<path d="M6 6l12 12M18 6 6 18" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"/>',
  clear: '<circle cx="12" cy="12" r="10"/><path d="M8.5 8.5l7 7M15.5 8.5l-7 7" stroke="#fff" stroke-width="2.2" stroke-linecap="round"/>',
  person: '<rect x="3.5" y="3.5" width="17" height="17" rx="3" fill="none" stroke="currentColor" stroke-width="1.8"/><circle cx="12" cy="10" r="3.2"/><path d="M6.2 19.5c1-2.6 3.2-4 5.8-4s4.8 1.4 5.8 4z"/>',
};
const sic = (n, size, color = '#000') => `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="${color}" style="color:${color};flex:none;display:block">${STORE_ICONS[n]}</svg>`;
const ratingStars = (size, color = '#c7c7cc') => `<span style="color:${color};font-size:${size}px;letter-spacing:1px">★★★★★</span>`;

function storeStatus() {
  return chrome(430, 932).replace(/fill="#fff"/g, 'fill="#000"').replace(/stroke="#fff"/g, 'stroke="#000"')
    .replace('class="status"', 'class="status" style="color:#000"').replace('<div class="home-ind"></div>', '<div class="home-ind" style="background:#000"></div>');
}
function storeTabbar(sel) {
  const tabs = [['today', 'Today'], ['games', 'Games'], ['apps', 'Apps'], ['arcade', 'Arcade'], ['search', 'Search']];
  return `<div style="position:absolute;left:18px;right:18px;bottom:30px;height:66px;border-radius:33px;background:rgba(250,250,252,.92);backdrop-filter:blur(20px);box-shadow:0 6px 24px rgba(0,0,0,.12), 0 0 0 .5px rgba(0,0,0,.08);display:flex;align-items:center;padding:0 5px;z-index:40">
    ${tabs.map(([k, t]) => `<div style="flex:1;height:56px;border-radius:28px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:3px;font-size:11px;font-weight:600;color:${k === sel ? STORE.blue : '#000'};background:${k === sel ? 'rgba(0,0,0,.06)' : 'none'}">${sic(k, 24, k === sel ? STORE.blue : '#000')}${t}</div>`).join('')}
  </div>`;
}
const storeIcon = (size) => `<img src="icon.png" style="width:${size}px;height:${size}px;border-radius:${size * 0.225}px;box-shadow:0 0 0 .5px rgba(0,0,0,.12);display:block;flex:none">`;
const getButton = (filled) => filled
  ? `<div style="height:34px;padding:0 24px;border-radius:17px;background:${STORE.blue};color:#fff;font-size:17px;font-weight:700;display:grid;place-items:center">Get</div>`
  : `<div style="height:32px;width:74px;border-radius:16px;background:${STORE.fill};color:${STORE.blue};font-size:16px;font-weight:700;display:grid;place-items:center">Get</div>`;

// 01.jpeg: Search tab, the AURU MUSIC result with the search result asset (3:2) under it.
function storeSearch() {
  const ph = (w, h, r = 6) => `<div style="width:${w}px;height:${h}px;border-radius:${r}px;background:${STORE.fill}"></div>`;
  return `<div class="screen" style="width:430px;height:932px;background:#fff;color:#000;font-family:Inter,system-ui,sans-serif">${storeStatus()}
    <div style="position:absolute;left:18px;right:18px;top:62px;display:flex;gap:12px;align-items:center">
      <div style="flex:1;height:46px;border-radius:23px;background:#fff;box-shadow:0 2px 12px rgba(0,0,0,.1), 0 0 0 .5px rgba(0,0,0,.06);display:flex;align-items:center;gap:8px;padding:0 14px;font-size:17px">
        ${sic('search', 20)}<span style="flex:1">auru music</span>${sic('clear', 19, '#b0b0b6')}</div>
      <div style="width:46px;height:46px;border-radius:50%;background:#fff;box-shadow:0 2px 12px rgba(0,0,0,.1), 0 0 0 .5px rgba(0,0,0,.06);display:grid;place-items:center">${sic('close', 22)}</div>
    </div>
    <div style="position:absolute;left:20px;right:20px;top:134px">
      <div style="display:flex;align-items:center;gap:13px">${storeIcon(62)}
        <div style="flex:1;min-width:0"><div style="font-size:17px;font-weight:600">${STORE.name}</div>
          <div style="font-size:13px;color:${STORE.gray};margin-top:2px">${STORE.subtitle}</div>
          <div style="margin-top:3px">${ratingStars(11)}</div></div>${getButton(false)}</div>
      <div style="display:flex;align-items:center;gap:6px;margin-top:10px;font-size:12px;font-weight:600;color:${STORE.gray}">${sic('person', 14, STORE.gray)}${STORE.developer}<span style="color:#d1d1d6;margin:0 4px">|</span>Music</div>
      <div style="width:390px;height:260px;border-radius:18px;margin-top:12px;overflow:hidden;position:relative;box-shadow:0 0 0 .5px rgba(0,0,0,.08)">
        <div style="position:absolute;left:0;top:0;transform:scale(${390 / 1920});transform-origin:0 0">${creativeCards('search')}</div></div>
    </div>
    <div style="position:absolute;left:20px;right:20px;top:500px;display:flex;flex-direction:column;gap:9px">
      <div style="display:flex;align-items:center;gap:13px">${ph(62, 62, 14)}<div style="flex:1;display:flex;flex-direction:column;gap:7px">${ph(80, 14)}${ph(150, 12)}${ratingStars(11, '#e5e5ea')}</div>${ph(74, 32, 16)}</div>
      <div style="display:flex;gap:8px;align-items:center">${ph(64, 12)}<span style="color:#e5e5ea">|</span>${ph(64, 12)}</div>
      <div style="display:flex;gap:8px">${ph(124, 260, 14)}${ph(124, 260, 14)}${ph(124, 260, 14)}</div>
    </div>
    ${storeTabbar('search')}</div>`;
}

// 02.jpeg: the product page with the header asset across the top (centre crop on iPhone).
function storeProduct() {
  const hh = 250, k = hh / CREATIVE.header.h, iw = CREATIVE.header.w * k; // full height, sides cropped
  const stat = (label, big, small) => `<div style="flex:1;text-align:center;display:flex;flex-direction:column;align-items:center;gap:5px">
      <div style="font-size:11px;font-weight:600;letter-spacing:.4px;color:#b0b0b6">${label}</div>
      <div style="font-size:20px;font-weight:700;color:#8e8e93;height:24px;display:flex;align-items:center">${big}</div>${small}</div>`;
  const shot = (f) => `<img src="../output/promo/${f}" style="width:232px;height:${232 * 2796 / 1290}px;border-radius:22px;flex:none;box-shadow:0 0 0 .5px rgba(0,0,0,.12)">`;
  return `<div class="screen" style="width:430px;height:932px;background:#fff;color:#000;font-family:Inter,system-ui,sans-serif">
    <div style="position:absolute;left:0;top:0;width:430px;height:${hh}px;overflow:hidden">
      <div style="position:absolute;top:0;left:${(430 - iw) / 2}px;transform:scale(${k});transform-origin:0 0">${creativeHeader()}</div></div>
    ${chrome(430, 932).replace('class="status"', 'class="status" style="color:#fff"').replace('<div class="home-ind"></div>', '<div class="home-ind" style="background:#000"></div>')}
    <div style="position:absolute;left:18px;top:62px;width:44px;height:44px;border-radius:50%;background:rgba(255,255,255,.22);backdrop-filter:blur(12px);display:grid;place-items:center;z-index:30">${sic('back', 22, '#fff')}</div>
    <div style="position:absolute;right:18px;top:62px;width:44px;height:44px;border-radius:50%;background:rgba(255,255,255,.22);backdrop-filter:blur(12px);display:grid;place-items:center;z-index:30">${sic('share', 22, '#fff')}</div>
    <div style="position:absolute;left:20px;right:20px;top:${hh + 22}px;display:flex;gap:16px">${storeIcon(112)}
      <div style="flex:1;display:flex;flex-direction:column;justify-content:space-between;padding:4px 0">
        <div><div style="font-size:24px;font-weight:700;letter-spacing:-.3px">${STORE.name}</div>
          <div style="font-size:15px;color:${STORE.gray};margin-top:3px">${STORE.subtitle}</div></div>
        <div style="display:flex">${getButton(true)}</div></div></div>
    <div style="position:absolute;left:20px;right:20px;top:${hh + 156}px;border-top:.5px solid #d1d1d6;padding-top:14px;display:flex">
      ${stat('NO RATINGS', '—', ratingStars(12))}<div style="width:.5px;background:#d1d1d6;margin:6px 0"></div>
      ${stat('AGE RATING', STORE.age, `<div style="font-size:13px;color:#b0b0b6">Years</div>`)}<div style="width:.5px;background:#d1d1d6;margin:6px 0"></div>
      ${stat('DEVELOPER', sic('person', 22, '#8e8e93'), `<div style="font-size:13px;color:#b0b0b6">${STORE.developer}</div>`)}</div>
    <div style="position:absolute;left:20px;top:${hh + 256}px;display:flex;gap:12px">${shot('01-home.png')}${shot('02-plaza.png')}</div>
    ${storeTabbar('apps')}</div>`;
}

// A real-device shot of an App Store page on a landscape canvas: one iPhone in the centre, its lower
// part running off the bottom edge (like Apple's marketing renders), so the top of the page is large.
//   view: 'product' (storeProduct) or 'search' (storeSearch); kind: 'search' (3:2) or 'universal' (16:9).
function devicePreview(view, kind) {
  const c = CREATIVE[kind];
  const visible = 640;                                  // page height (of 932) that stays on the canvas
  const top = c.h * 0.09;
  const k = (c.h - top) / (visible + 16);               // screen scale
  const pad = 16 * k, ring = 3.5 * k, sw = 430 * k, sh = 932 * k;
  const pw = sw + 2 * pad, left = (c.w - pw) / 2;
  const page = view === 'product' ? storeProduct() : storeSearch();
  return `<div class="creative" style="width:${c.w}px;height:${c.h}px">
    ${auroraBackdrop(c.w, c.h, view === 'product' ? 21 : 37)}
    <div style="position:absolute;left:${c.w / 2 - pw * 0.9}px;top:${top + sh * 0.05}px;width:${pw * 1.8}px;height:${c.h}px;border-radius:50%;background:radial-gradient(closest-side, rgba(160,120,255,.38), transparent);filter:blur(${40 * k}px)"></div>
    <div style="position:absolute;left:${left}px;top:${top}px;width:${pw}px;height:${sh + 2 * pad}px;border-radius:${78 * k}px;padding:${pad - ring}px;
      background:linear-gradient(145deg,#f1f2f5,#a7aab2 22%,#d9dbe0 50%,#8e9199 78%,#e6e8ec);
      box-shadow:0 ${30 * k}px ${90 * k}px rgba(0,0,0,.55), inset 0 0 0 ${1.2 * k}px rgba(255,255,255,.7)">
      <div style="width:100%;height:100%;border-radius:${(78 - 16 + 3.5) * k}px;background:#000;padding:${ring}px">
        <div style="width:${sw}px;height:${sh}px;border-radius:${62 * k}px;overflow:hidden;position:relative">
          <div style="position:absolute;left:0;top:0;transform:scale(${k});transform-origin:0 0">${page}</div>
        </div></div></div>
  </div>`;
}

// ---------------------------------------------------------------- boot
const root = document.getElementById('root');
if (MODE === 'raw') {
  root.innerHTML = `<div class="screen" style="width:${VW}px;height:${VH}px">${SCREENS[Q.get('s') || 'home'](VW, VH)}</div>`;
} else if (MODE === 'header') {
  root.innerHTML = creativeHeader();
} else if (MODE === 'search' || MODE === 'universal') {
  root.innerHTML = creativeCards(MODE);
} else if (MODE === 'store-search') {
  root.innerHTML = storeSearch();
} else if (MODE === 'store-product') {
  root.innerHTML = storeProduct();
} else if (MODE === 'device') {
  root.innerHTML = devicePreview(Q.get('view') || 'product', Q.get('kind') || 'search');
} else {
  root.innerHTML = promo(+Q.get('s') || 1);
}
drawGlobes(root);
// Headlines stay on their two lines: shrink a line that is wider than the slide instead of wrapping it.
function fitHeadlines() {
  root.querySelectorAll(".promo h1").forEach((h) => {
    h.style.whiteSpace = "nowrap";
    let fs = parseFloat(h.style.fontSize);
    const range = document.createRange(), k = Math.min(VW / 430, VH / 932);
    range.selectNodeContents(h);
    while (range.getBoundingClientRect().width / k > 396 && fs > 20) h.style.fontSize = `${--fs}px`;
  });
}
document.fonts.ready.then(() => { fitHeadlines(); requestAnimationFrame(() => (window.__ready = true)); });
