#!/usr/bin/env node
// Studio renderer: HTML (three.js / canvas / DOM animation) -> MP4, frame by frame, then optional voice + music.
//
//   node render.mjs <page.html> --out <video.mp4> [--voice vo.wav] [--music bed.wav] [--music-volume 0.25]
//                   [--fps 30] [--duration 15] [--size 1080x1920] [--gpu] [--frames-only]
//   node render.mjs <page.html> --serve          # open http://127.0.0.1:<port>/ to preview the page in a browser
//
// Page contract (see templates/reel-threejs/index.html):
//   window.STUDIO = { width, height, fps, duration, ready /* Promise|bool */, seek(t) /* draw time t (s), may return a Promise */ }
// The page folder is served at "/", and this studio's node_modules at "/_studio/" (three: /_studio/three/build/three.module.js).
// Time is stepped exactly (no real-time recording), so slow software WebGL still gives a smooth video.
import { spawn, execFileSync, spawnSync } from 'node:child_process';
import { createServer } from 'node:http';
import { createReadStream, existsSync, statSync, mkdirSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright-core';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const CHROME = [process.env.STUDIO_CHROME, 'C:/Program Files/Google/Chrome/Application/chrome.exe',
  'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe'].find(p => p && existsSync(p));
const FFMPEG = process.env.STUDIO_FFMPEG || 'ffmpeg';

// NVENC on the side GPU: with two NVIDIA cards the one with the most VRAM runs the model (scripts\llama.ps1 pins it),
// so encoding goes to the smallest one. One card only -> CPU libx264, the model's VRAM stays untouched.
// STUDIO_GPU_INDEX=<n> forces a card (nvidia-smi index), STUDIO_GPU_INDEX=none forces libx264.
function sideGpuIndex() {
  const forced = process.env.STUDIO_GPU_INDEX;
  if (forced) return forced === 'none' ? null : forced;
  try {
    const rows = execFileSync('nvidia-smi', ['--query-gpu=index,memory.total', '--format=csv,noheader,nounits'],
      { encoding: 'utf8', timeout: 10000 }).trim().split(/\r?\n/).map(l => l.split(',').map(s => s.trim()));
    if (rows.length < 2) return null;
    return rows.sort((x, y) => Number(x[1]) - Number(y[1]))[0][0];
  } catch { return null; }
}
// NVENC can still be unusable: ffmpeg 9.x needs driver >= 610, while a GTX 10xx keeps the machine on driver 581
// (2026-12-19). A 1-frame test encode decides; on failure the video is encoded on the CPU as before.
function nvencWorks(gpu) {
  const r = spawnSync(FFMPEG, ['-hide_banner', '-loglevel', 'error', '-f', 'lavfi', '-i', 'color=c=black:s=256x256:d=0.1',
    '-frames:v', '1', '-c:v', 'h264_nvenc', '-gpu', String(gpu), '-f', 'null', '-'],
    { encoding: 'utf8', timeout: 30000, env: { ...process.env, CUDA_DEVICE_ORDER: 'PCI_BUS_ID' } });
  if (r.status === 0) return true;
  console.log(`NVENC on GPU ${gpu} unavailable (${(r.stderr || r.error?.message || '').trim().split('\n')[0]}), using libx264`);
  return false;
}
function encoderArgs(gpu) {
  if (gpu === null) return ['-c:v', 'libx264', '-preset', 'medium', '-crf', '18'];
  return ['-c:v', 'h264_nvenc', '-gpu', String(gpu), '-preset', 'p5', '-tune', 'hq', '-rc', 'vbr', '-cq', '19', '-b:v', '0'];
}

function parseArgs(argv) {
  const a = { _: [] };
  for (let i = 0; i < argv.length; i++) {
    const k = argv[i];
    if (!k.startsWith('--')) { a._.push(k); continue; }
    const name = k.slice(2);
    if (['gpu', 'serve', 'frames-only'].includes(name)) a[name] = true;
    else a[name] = argv[++i];
  }
  return a;
}
const die = (msg) => { console.error('ERROR: ' + msg); process.exit(1); };

const TYPES = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css',
  '.json': 'application/json', '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.webp': 'image/webp',
  '.svg': 'image/svg+xml', '.glb': 'model/gltf-binary', '.gltf': 'model/gltf+json', '.woff2': 'font/woff2', '.ttf': 'font/ttf',
  '.mp3': 'audio/mpeg', '.wav': 'audio/wav', '.mp4': 'video/mp4', '.hdr': 'application/octet-stream' };

function serve(rootDir) {
  const mounts = [['/_studio/', path.join(HERE, 'node_modules')], ['/', rootDir]];
  const server = createServer((req, res) => {
    const url = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    for (const [prefix, dir] of mounts) {
      if (!url.startsWith(prefix)) continue;
      let file = path.join(dir, url.slice(prefix.length));
      if (!file.startsWith(dir)) break;                      // no ../ escapes
      if (existsSync(file) && statSync(file).isDirectory()) file = path.join(file, 'index.html');
      if (!existsSync(file)) break;
      res.writeHead(200, { 'Content-Type': TYPES[path.extname(file).toLowerCase()] || 'application/octet-stream' });
      createReadStream(file).pipe(res);
      return;
    }
    res.writeHead(404); res.end('not found');
  });
  return new Promise(r => server.listen(0, '127.0.0.1', () => r(server)));
}

function run(cmd, args, opts = {}) {
  return new Promise((resolve, reject) => {
    const p = spawn(cmd, args, { stdio: ['ignore', 'ignore', 'pipe'], ...opts });
    let err = '';
    p.stderr?.on('data', d => { err = (err + d).slice(-4000); });
    p.on('error', reject);
    p.on('close', code => code === 0 ? resolve() : reject(new Error(`${cmd} exited ${code}: ${err.trim().split('\n').slice(-3).join(' | ')}`)));
  });
}

async function main() {
  const a = parseArgs(process.argv.slice(2));
  const page = a._[0];
  if (!page) die('usage: node render.mjs <page.html> --out <video.mp4> (see README.md)');
  const pagePath = path.resolve(page);
  if (!existsSync(pagePath)) die(`no such page: ${pagePath}`);
  if (!CHROME) die('Google Chrome not found (set STUDIO_CHROME)');

  const server = await serve(path.dirname(pagePath));
  const pageUrl = `http://127.0.0.1:${server.address().port}/${encodeURIComponent(path.basename(pagePath))}`;
  if (a.serve) { console.log(`Preview: ${pageUrl}  (Ctrl+C to stop)`); return; }
  if (!a.out) die('give --out <video.mp4>');
  const out = path.resolve(a.out);
  mkdirSync(path.dirname(out), { recursive: true });

  const gl = a.gpu ? ['--use-angle=d3d11'] : ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'];
  const browser = await chromium.launch({ executablePath: CHROME, headless: true,
    args: ['--hide-scrollbars', '--mute-audio', '--disable-background-timer-throttling', ...gl] });
  const t0 = Date.now();
  try {
    const probe = await browser.newPage();
    const errors = [];
    probe.on('pageerror', e => errors.push(e.message));
    await probe.goto(pageUrl, { waitUntil: 'load', timeout: 60000 });
    await probe.waitForFunction('window.STUDIO && typeof window.STUDIO.seek === "function"', null, { timeout: 30000 })
      .catch(() => die('the page has no window.STUDIO.seek(t) (see templates/reel-threejs). ' + errors.join(' | ')));
    const meta = await probe.evaluate(async () => { await window.STUDIO.ready; const s = window.STUDIO;
      return { width: s.width, height: s.height, fps: s.fps, duration: s.duration }; });
    await probe.close();
    const [w, h] = (a.size || `${meta.width || 1080}x${meta.height || 1920}`).split('x').map(Number);
    const fps = Number(a.fps || meta.fps || 30);
    const duration = Number(a.duration || meta.duration || 10);
    const frames = Math.round(fps * duration);

    const ctx = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: 1 });
    const p = await ctx.newPage();
    p.on('pageerror', e => errors.push(e.message));
    await p.goto(pageUrl, { waitUntil: 'load', timeout: 60000 });
    await p.evaluate(async () => { await window.STUDIO.ready; });

    const silent = a.voice || a.music ? out.replace(/\.mp4$/i, '') + '.video.mp4' : out;
    let encGpu = sideGpuIndex();
    if (encGpu !== null && !nvencWorks(encGpu)) encGpu = null;
    console.log(encGpu === null ? 'encoder: libx264 (CPU)' : `encoder: h264_nvenc on GPU ${encGpu}`);
    const ff = spawn(FFMPEG, ['-y', '-loglevel', 'error', '-f', 'image2pipe', '-framerate', String(fps), '-i', '-',
      ...encoderArgs(encGpu), '-pix_fmt', 'yuv420p', '-r', String(fps),
      '-movflags', '+faststart', silent],
      // PCI_BUS_ID: NVENC's -gpu then counts cards in the same order as nvidia-smi's index
      { stdio: ['pipe', 'ignore', 'pipe'], env: { ...process.env, CUDA_DEVICE_ORDER: 'PCI_BUS_ID' } });
    let ffErr = '';
    ff.stderr.on('data', d => { ffErr += d; });
    const ffDone = new Promise((res, rej) => ff.on('close', c => c === 0 ? res() : rej(new Error('ffmpeg: ' + ffErr.trim()))));

    for (let i = 0; i < frames; i++) {
      const t = i / fps;
      await p.evaluate(async (tt) => { await window.STUDIO.seek(tt); }, t);
      const buf = await p.screenshot({ type: 'jpeg', quality: 92, clip: { x: 0, y: 0, width: w, height: h } });
      if (!ff.stdin.write(buf)) await new Promise(r => ff.stdin.once('drain', r));
      if (i % (fps * 2) === 0) process.stdout.write(`frame ${i}/${frames}\r`);
    }
    ff.stdin.end();
    await ffDone;
    await ctx.close();
    if (errors.length) console.log('page errors: ' + errors.slice(0, 3).join(' | '));

    if (a.voice || a.music) {
      const args = ['-y', '-loglevel', 'error', '-i', silent];
      const parts = [];
      let n = 1;
      if (a.voice) { args.push('-i', path.resolve(a.voice)); parts.push(`[${n}:a]aresample=48000,apad[v]`); n++; }
      if (a.music) { args.push('-stream_loop', '-1', '-i', path.resolve(a.music));
        parts.push(`[${n}:a]aresample=48000,volume=${a.voice ? (a['music-volume'] || 0.22) : (a['music-volume'] || 0.8)}[m]`); n++; }
      const inputs = (a.voice ? '[v]' : '') + (a.music ? '[m]' : '');
      const mix = a.voice && a.music ? `${inputs}amix=inputs=2:duration=longest:dropout_transition=0:normalize=0[mx]` : `${inputs}anull[mx]`;
      const fade = `[mx]atrim=0:${duration},afade=t=out:st=${Math.max(0, duration - 1)}:d=1,loudnorm=I=-16:TP=-1.5:LRA=11[a]`;
      args.push('-filter_complex', [...parts, mix, fade].join(';'), '-map', '0:v', '-map', '[a]',
        '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k', '-ar', '48000', '-t', String(duration), '-movflags', '+faststart', out);
      await run(FFMPEG, args);
    }
    const secs = ((Date.now() - t0) / 1000).toFixed(0);
    console.log(`OK: ${out} (${w}x${h}, ${fps} fps, ${duration}s, ${frames} frames, ${(statSync(out).size / 1e6).toFixed(1)} MB, ${secs}s to render)`);
  } finally {
    await browser.close();
    server.close();
  }
}
main().catch(e => die(e.message));
