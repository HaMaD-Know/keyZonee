// Draws KeyZonee's icon and README banner. All artwork is original and defined here as SVG.
//
// Usage: node Scripts/generate_assets.mjs     (needs Playwright with Chromium)
//
// The PNG files are committed, so this only has to run when the artwork changes.
import { mkdirSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const { chromium } = createRequire(import.meta.url)('playwright');
const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const assets = join(root, 'KeyZonee', 'Assets.xcassets');
const images = join(root, 'docs', 'images');

const VIOLET = '#7D45F2', INDIGO = '#5B4CF5', BLUE = '#3882FA';

/** The "K" mark in a 100 x 100 box, with a space bar underneath. */
const mark = (stroke, width = 13) => `
  <g fill="none" stroke="${stroke}" stroke-width="${width}" stroke-linecap="round" stroke-linejoin="round">
    <path d="M30 14 V66"/><path d="M70 14 L42 40 L70 66"/>
    <path d="M30 90 H70" stroke-width="${width * 0.72}" opacity="0.75"/>
  </g>`;

function icon(variant) {
  const styles = {
    light: { background: 'url(#brand)', cap: 'rgba(255,255,255,0.17)', edge: 'rgba(255,255,255,0.55)', stroke: '#FFFFFF' },
    dark: { background: 'url(#night)', cap: 'rgba(255,255,255,0.05)', edge: 'rgba(160,140,255,0.45)', stroke: 'url(#glow)' },
    tinted: { background: '#000000', cap: 'rgba(255,255,255,0.10)', edge: 'rgba(255,255,255,0.40)', stroke: '#FFFFFF' },
  };
  const s = styles[variant];
  return `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
    <defs>
      <linearGradient id="brand" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0" stop-color="${VIOLET}"/><stop offset="0.5" stop-color="${INDIGO}"/><stop offset="1" stop-color="${BLUE}"/>
      </linearGradient>
      <linearGradient id="night" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0" stop-color="#1D1440"/><stop offset="1" stop-color="#0B1230"/>
      </linearGradient>
      <linearGradient id="glow" gradientUnits="userSpaceOnUse" x1="20" y1="10" x2="80" y2="95">
        <stop offset="0" stop-color="#B79BFF"/><stop offset="1" stop-color="#6FB1FF"/>
      </linearGradient>
      <radialGradient id="shine" cx="0.25" cy="0.1" r="0.9">
        <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.32"/><stop offset="0.6" stop-color="#FFFFFF" stop-opacity="0"/>
      </radialGradient>
      <filter id="shadow" x="-30%" y="-30%" width="160%" height="160%">
        <feDropShadow dx="0" dy="26" stdDeviation="30" flood-color="#160A45" flood-opacity="0.38"/>
      </filter>
    </defs>
    <rect width="1024" height="1024" fill="${s.background}"/>
    ${variant === 'light' ? '<rect width="1024" height="1024" fill="url(#shine)"/>' : ''}
    <g filter="${variant === 'tinted' ? '' : 'url(#shadow)'}">
      <rect x="192" y="192" width="640" height="640" rx="168" fill="${s.cap}" stroke="${s.edge}" stroke-width="10"/>
    </g>
    <svg x="277" y="262" width="470" height="500" viewBox="0 0 100 104">${mark(s.stroke)}</svg>
  </svg>`;
}

function banner() {
  const keys = [];
  const rows = ['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM'];
  const size = 62, gap = 10;
  rows.forEach((row, r) => {
    const width = row.length * (size + gap) - gap;
    const x0 = 380 - width / 2;
    [...row].forEach((letter, c) => {
      const accent = 'KEYZON'.includes(letter);
      const x = x0 + c * (size + gap), y = r * (size + gap + 4);
      keys.push(`<rect x="${x}" y="${y}" width="${size}" height="${size}" rx="16"
        fill="rgba(255,255,255,${accent ? 0.92 : 0.16})" stroke="rgba(255,255,255,0.35)" stroke-width="1.5"/>
        <text x="${x + size / 2}" y="${y + size / 2 + 10}" text-anchor="middle" font-size="28" font-weight="600"
        fill="${accent ? INDIGO : '#FFFFFF'}">${letter}</text>`);
    });
  });
  const y = 3 * (size + gap + 4);
  keys.push(`<rect x="170" y="${y}" width="420" height="${size}" rx="16" fill="rgba(255,255,255,0.16)"
    stroke="rgba(255,255,255,0.35)" stroke-width="1.5"/>`);
  return `<svg xmlns="http://www.w3.org/2000/svg" width="1600" height="480" viewBox="0 0 1600 480"
      font-family="'Nunito','Quicksand','DejaVu Sans',sans-serif">
    <defs>
      <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0" stop-color="#6A33E0"/><stop offset="0.55" stop-color="${INDIGO}"/><stop offset="1" stop-color="${BLUE}"/>
      </linearGradient>
      <radialGradient id="orb"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.22"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/></radialGradient>
    </defs>
    <rect width="1600" height="480" rx="36" fill="url(#bg)"/>
    <circle cx="180" cy="40" r="360" fill="url(#orb)"/><circle cx="1420" cy="480" r="420" fill="url(#orb)"/>
    <rect x="90" y="142" width="196" height="196" rx="52" fill="rgba(255,255,255,0.17)" stroke="rgba(255,255,255,0.5)" stroke-width="3"/>
    <svg x="115" y="162" width="146" height="156" viewBox="0 0 100 104">${mark('#FFFFFF')}</svg>
    <text x="326" y="226" font-size="92" font-weight="800" fill="#FFFFFF">KeyZonee</text>
    <text font-size="29" fill="#FFFFFF" opacity="0.9"><tspan x="330" y="284">A private, open-source keyboard</tspan><tspan x="330" y="324">for iPhone and iPad</tspan></text>
    <g transform="translate(905 108) rotate(-4 380 140) scale(0.86)">${keys.join('')}</g>
  </svg>`;
}

const json = (path, value) => writeFileSync(path, JSON.stringify(value, null, 2) + '\n');
const info = { author: 'xcode', version: 1 };
const iconSet = join(assets, 'AppIcon.appiconset');
for (const path of [iconSet, join(assets, 'AccentColor.colorset'), join(assets, 'LaunchBackground.colorset'), images]) {
  mkdirSync(path, { recursive: true });
}

const browser = await chromium.launch();
async function render(svg, width, height, path, transparent = false) {
  const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: 1 });
  await page.setContent(`<style>*{margin:0}svg{display:block}</style>${svg}`);
  await page.screenshot({ path, omitBackground: transparent });
  await page.close();
}
for (const variant of ['light', 'dark', 'tinted']) {
  await render(icon(variant), 1024, 1024, join(iconSet, `icon-${variant}.png`));
}
await render(banner(), 1600, 480, join(images, 'banner.png'), true);
await browser.close();

const iconEntry = (file, appearance) => ({
  ...(appearance ? { appearances: [{ appearance: 'luminosity', value: appearance }] } : {}),
  filename: file, idiom: 'universal', platform: 'ios', size: '1024x1024',
});
json(join(assets, 'Contents.json'), { info });
json(join(iconSet, 'Contents.json'), {
  images: [iconEntry('icon-light.png'), iconEntry('icon-dark.png', 'dark'), iconEntry('icon-tinted.png', 'tinted')], info,
});

const color = (hex, appearance) => ({
  ...(appearance ? { appearances: [{ appearance: 'luminosity', value: appearance }] } : {}),
  color: {
    'color-space': 'srgb',
    components: { alpha: '1.000', red: `0x${hex.slice(0, 2)}`, green: `0x${hex.slice(2, 4)}`, blue: `0x${hex.slice(4, 6)}` },
  },
  idiom: 'universal',
});
json(join(assets, 'AccentColor.colorset', 'Contents.json'), { colors: [color('5B4CF5'), color('9C8FFF', 'dark')], info });
json(join(assets, 'LaunchBackground.colorset', 'Contents.json'), { colors: [color('F2F2F7'), color('000000', 'dark')], info });
