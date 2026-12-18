// Rebuild assets/background-gallery.html for a user-specified wallpaper directory.
// Usage: node build_background_gallery.js <directory>
//        node build_background_gallery.js --dir <directory>
// Requires sharp (resolved from NODE_PATH, then the user-level node_modules).
const fs = require('fs');
const path = require('path');
const os = require('os');

const home = os.homedir();
let sharp;
try {
  sharp = require('sharp');
} catch (e) {
  sharp = require(path.join(home, 'node_modules', 'sharp'));
}

const args = process.argv.slice(2);
const dir = (args[0] === '--dir' ? args[1] : args[0]) || '';
if (!dir) {
  console.error('Usage: node build_background_gallery.js <directory>');
  process.exit(1);
}
if (!fs.existsSync(dir) || !fs.statSync(dir).isDirectory()) {
  console.error('Directory not found: ' + dir);
  process.exit(1);
}

const htmlPath = path.join(__dirname, '..', 'assets', 'background-gallery.html');

// Resolve the active background image from settings.json (JSONC-aware: regex only).
function currentName() {
  const local = process.env.LOCALAPPDATA ||
    path.join(home, 'AppData', 'Local');
  const candidates = [
    path.join(local, 'Packages', 'Microsoft.WindowsTerminal_8wekyb3d8bbwe', 'LocalState', 'settings.json'),
    path.join(local, 'Packages', 'Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe', 'LocalState', 'settings.json'),
    path.join(local, 'Microsoft', 'Windows Terminal', 'settings.json')
  ].filter(p => fs.existsSync(p));
  if (!candidates.length) return '';
  const raw = fs.readFileSync(candidates[0], 'utf8');
  const m = raw.match(/"backgroundImage"\s*:\s*"([^"]+)"/);
  if (!m) return '';
  const value = m[1].replace(/\\\\/g, '\\');
  if (!/^[a-z]:[\\/]/i.test(value)) return '';
  return path.basename(value);
}

// Replace whole lines by prefix so the embedded data stays a single line.
function replaceLine(lines, prefix, newLine) {
  const idx = lines.findIndex(l => l.startsWith(prefix));
  if (idx < 0) throw new Error('Missing line in gallery: ' + prefix);
  lines[idx] = newLine;
}

(async () => {
  const names = fs.readdirSync(dir)
    .filter(n => /\.(jpg|jpeg|png|gif|webp)$/i.test(n))
    .sort((a, b) => a.localeCompare(b, undefined, { numeric: true }));
  if (!names.length) {
    console.error('No images found in: ' + dir);
    process.exit(1);
  }

  const images = [];
  for (const n of names) {
    try {
      const buf = await sharp(path.join(dir, n))
        .resize({ width: 1000, withoutEnlargement: true })
        .jpeg({ quality: 72 })
        .toBuffer();
      images.push({ n, b64: buf.toString('base64') });
    } catch (e) {
      console.error('  [skip] ' + n + ': ' + e.message);
    }
  }
  if (!images.length) {
    console.error('No readable images in: ' + dir);
    process.exit(1);
  }

  const lines = fs.readFileSync(htmlPath, 'utf8').split(/\r?\n/);
  const jsStr = s => JSON.stringify(s);
  replaceLine(lines, 'const DIR=', 'const DIR=' + jsStr(path.resolve(dir)) + ';');
  replaceLine(lines, 'const CURRENT=', 'const CURRENT=' + jsStr(currentName()) + ';');
  replaceLine(lines, 'const IMAGES=', 'const IMAGES=' + JSON.stringify(images) + ';');

  const totalIdx = lines.findIndex(l => l.includes('id="total"'));
  if (totalIdx >= 0) {
    lines[totalIdx] = lines[totalIdx].replace(/id="total">\d+</, 'id="total">' + images.length + '<');
  }

  fs.writeFileSync(htmlPath, lines.join('\n'), 'utf8');
  console.log('[OK] Gallery rebuilt: ' + images.length + ' image(s) from ' + path.resolve(dir));
  console.log('[OK] Current background: ' + (currentName() || '(none)'));
  console.log('[OK] Written: ' + htmlPath);
})();
