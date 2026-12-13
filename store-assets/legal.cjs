// npm run legal generates three multilingual pages for static hosting.
const fs = require('fs');
const path = require('path');

const SOURCE = path.join(__dirname, '..', 'AURU MUSIC', 'Services', 'Localization.swift');
const OUT = path.join(__dirname, 'output', 'legal');
const LANGS = ['zh', 'en', 'ar'];
const LANG_ATTR = { zh: 'zh-Hans', en: 'en', ar: 'ar' };
const LANG_LABEL = { zh: '中文', en: 'English', ar: 'العربية' };
const EMAIL = 'jenyhssy@gmail.com';

const swift = fs.readFileSync(SOURCE, 'utf8');

/** The three (zh, en, ar) multi-line strings of one L10n entry, indentation removed. */
function texts(key) {
  const start = swift.indexOf(`"${key}": (`);
  if (start < 0) throw new Error(`${key} not found in ${SOURCE}`);
  const end = swift.indexOf('\n        ),', start);
  const block = swift.slice(start, end);
  const parts = [...block.matchAll(/"""\n([\s\S]*?)\n([ \t]*)"""/g)].map(([, body, indent]) =>
    body.split('\n').map((line) => (line.startsWith(indent) ? line.slice(indent.length) : line.trimStart())).join('\n'),
  );
  if (parts.length !== 3) throw new Error(`${key}: expected 3 languages, found ${parts.length}`);
  return Object.fromEntries(LANGS.map((lang, i) => [lang, parts[i]]));
}

const DOCS = {
  privacy: { file: 'privacy.html', content: texts('privacyBody') },
  terms: {
    file: 'terms.html',
    content: texts('termsBody'),
    linkWords: { zh: '隐私政策', en: 'Privacy Policy', ar: 'سياسة الخصوصية' },
  },
  rules: { file: 'rules.html', content: texts('rules.body') },
  support: { file: 'support.html', content: require('./src/support.cjs') },
};

const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

function inline(text, lang, doc) {
  let html = esc(text).replace(EMAIL, `<a href="mailto:${EMAIL}">${EMAIL}</a>`);
  if (doc.linkWords && !doc.linked[lang] && html.includes(doc.linkWords[lang])) {
    html = html.replace(doc.linkWords[lang], `<a href="${DOCS.privacy.file}#${lang}">${doc.linkWords[lang]}</a>`);
    doc.linked[lang] = true;
  }
  return html;
}

/** Plain text → title, effective date and HTML body (numbered headings, bullets, paragraphs). */
function render(text, lang, doc) {
  const lines = text.split('\n');
  const title = lines.shift().trim();
  let effective = '';
  const out = [];
  let list = false;
  const closeList = () => {
    if (list) out.push('</ul>');
    list = false;
  };
  for (const raw of lines) {
    const line = raw.trim();
    if (!line) { closeList(); continue; }
    if (!effective && !out.length && /\d{4}/.test(line)) { effective = line; continue; }
    if (/^\d+\.\s/.test(line)) { closeList(); out.push(`<h2>${esc(line)}</h2>`); continue; }
    if (line.startsWith('• ')) {
      if (!list) out.push('<ul>');
      list = true;
      out.push(`<li>${inline(line.slice(2), lang, doc)}</li>`);
      continue;
    }
    closeList();
    out.push(`<p>${inline(line, lang, doc)}</p>`);
  }
  closeList();
  return { title, effective, body: out.join('\n') };
}

function page(name) {
  const doc = { ...DOCS[name], linked: {} };
  const others = Object.keys(DOCS).filter((key) => key !== name);
  const sections = LANGS.map((lang) => {
    const { title, effective, body } = render(doc.content[lang], lang, doc);
    const links = others.map((key) => {
      const { file, content } = DOCS[key];
      const label = content[lang].split('\n')[0].trim();
      return `<a href="${file}#${lang}">${esc(label)}</a>`;
    });
    return { lang, title, html: `
  <article id="${lang}" lang="${LANG_ATTR[lang]}" dir="${lang === 'ar' ? 'rtl' : 'ltr'}" data-title="${esc(title)}">
    <header>
      <h1>${esc(title)}</h1>${effective ? `
      <p class="meta">${esc(effective)}</p>` : ''}
    </header>
${body.replace(/^/gm, '    ')}
    <footer>
      ${links.join(' <span>·</span> ')}
      <span>·</span>
      <a href="mailto:${EMAIL}">${EMAIL}</a>
    </footer>
  </article>` };
  });

  const nav = LANGS.map((lang) => `<a href="#${lang}" lang="${LANG_ATTR[lang]}">${LANG_LABEL[lang]}</a>`).join('\n    ');
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(sections[1].title)}</title>
<meta name="description" content="${esc(sections[1].title)} · ${esc(sections[0].title)} · ${esc(sections[2].title)}">
<link rel="icon" href="icon.png">
<style>
  :root { color-scheme: light dark; --bg: #fafafc; --fg: #1c1c22; --muted: #6b6b78; --line: #e4e4ec; --accent: #8e44ec; }
  @media (prefers-color-scheme: dark) { :root { --bg: #0b0c14; --fg: #ececf2; --muted: #9a9aab; --line: #262838; --accent: #b98cff; } }
  * { box-sizing: border-box; }
  body { margin: 0; background: var(--bg); color: var(--fg);
    font: 16px/1.75 -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif; }
  :lang(zh-Hans) { font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", "Noto Sans CJK SC", sans-serif; }
  :lang(ar) { font-family: -apple-system, BlinkMacSystemFont, "Geeza Pro", "Noto Naskh Arabic", "Segoe UI", Tahoma, sans-serif; }
  .bar { position: sticky; top: 0; z-index: 1; display: flex; align-items: center; justify-content: space-between; gap: 12px;
    padding: 12px max(20px, calc(50% - 360px)); background: color-mix(in srgb, var(--bg) 86%, transparent);
    backdrop-filter: saturate(1.6) blur(14px); -webkit-backdrop-filter: saturate(1.6) blur(14px); border-bottom: 1px solid var(--line); }
  @media (max-width: 420px) { .bar { flex-direction: column; gap: 4px; } }
  .brand { display: flex; align-items: center; gap: 10px; font-weight: 700; letter-spacing: .02em; }
  .brand img { width: 28px; height: 28px; border-radius: 7px; }
  nav { display: flex; gap: 4px; }
  nav a { padding: 4px 10px; border-radius: 999px; color: var(--muted); text-decoration: none; font-size: 14px; }
  nav a[aria-current="true"] { background: var(--accent); color: #fff; }
  main { max-width: 720px; margin: 0 auto; padding: 8px 20px 64px; }
  article { padding-top: 28px; scroll-margin-top: 64px; }
  article + article { border-top: 1px solid var(--line); margin-top: 40px; }
  .js article { display: none; }
  .js article.on { display: block; border-top: 0; margin-top: 0; }
  h1 { font-size: 28px; line-height: 1.3; margin: 0 0 6px; }
  .meta { color: var(--muted); margin: 0 0 24px; font-size: 14px; }
  h2 { font-size: 18px; margin: 32px 0 8px; }
  p, li { margin: 0 0 12px; }
  ul { padding-inline-start: 22px; margin: 0 0 12px; }
  a { color: var(--accent); overflow-wrap: anywhere; }
  a[href^="mailto:"] { direction: ltr; unicode-bidi: isolate; }
  footer { margin-top: 40px; padding-top: 16px; border-top: 1px solid var(--line); color: var(--muted); font-size: 14px; display: flex; flex-wrap: wrap; gap: 8px; }
  [dir="rtl"] { font-size: 17px; }
</style>
</head>
<body>
<div class="bar">
  <div class="brand"><img src="icon.png" alt="">AURU MUSIC</div>
  <nav aria-label="Language">
    ${nav}
  </nav>
</div>
<main>${sections.map((s) => s.html).join('\n')}
</main>
<script>
  // Shows one language: the #zh / #en / #ar in the link, else the browser language, else English.
  // Without JavaScript all three are shown one after another.
  (function () {
    var langs = ${JSON.stringify(LANGS)};
    function pick() {
      var hash = location.hash.slice(1);
      if (langs.indexOf(hash) >= 0) return hash;
      var nav = (navigator.languages && navigator.languages[0]) || navigator.language || 'en';
      nav = nav.toLowerCase();
      return nav.indexOf('zh') === 0 ? 'zh' : nav.indexOf('ar') === 0 ? 'ar' : 'en';
    }
    function show() {
      var lang = pick();
      document.documentElement.classList.add('js');
      document.querySelectorAll('article').forEach(function (a) {
        a.classList.toggle('on', a.id === lang);
        if (a.id === lang) { document.title = a.dataset.title; document.documentElement.lang = a.lang; }
      });
      document.querySelectorAll('nav a').forEach(function (a) {
        a.setAttribute('aria-current', a.getAttribute('href') === '#' + lang ? 'true' : 'false');
      });
      // The browser jumps to the #lang anchor after this runs; start at the top instead.
      setTimeout(function () { window.scrollTo(0, 0); }, 0);
    }
    window.addEventListener('hashchange', show);
    show();
  })();
</script>
</body>
</html>
`;
}

fs.mkdirSync(OUT, { recursive: true });
for (const name of Object.keys(DOCS)) {
  fs.writeFileSync(path.join(OUT, DOCS[name].file), page(name));
  console.log('wrote', path.join('output', 'legal', DOCS[name].file));
}
fs.copyFileSync(path.join(__dirname, 'src', 'icon-128.png'), path.join(OUT, 'icon.png'));
console.log('wrote', path.join('output', 'legal', 'icon.png'));
