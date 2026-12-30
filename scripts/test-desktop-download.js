// Checks that a packaged desktop build saves videos with sound, using only its bundled tools.
// Usage: node scripts/test-desktop-download.js <resources dir>
// YouTube blocks CI machines, so the app's own download code is pointed at a local DASH
// stream, which has separate video and audio files just like YouTube.
const cp = require('child_process');
const fs = require('fs');
const http = require('http');
const os = require('os');
const path = require('path');

const resources = path.resolve(process.argv[2]);
const exe = process.platform === 'win32' ? '.exe' : '';
const tool = name => path.join(resources, 'bin', name + exe);
const work = fs.mkdtempSync(path.join(os.tmpdir(), 'auratube-test-'));

// Behave like the installed app on a machine without ffmpeg.
process.resourcesPath = resources;
os.homedir = () => work;

cp.execFileSync(tool('ffmpeg'), ['-v', 'error',
  '-f', 'lavfi', '-i', 'testsrc=s=640x360:r=25:d=6', '-f', 'lavfi', '-i', 'sine=d=6',
  '-c:v', 'mpeg4', '-c:a', 'aac', '-f', 'dash', 'manifest.mpd'], { cwd: work, stdio: 'inherit' });

const server = http.createServer((req, res) => {
  const file = path.join(work, path.basename(req.url));
  if (!fs.existsSync(file)) { res.writeHead(404); return res.end(); }
  res.writeHead(200, { 'Content-Type': file.endsWith('.mpd') ? 'application/dash+xml' : 'video/mp4' });
  fs.createReadStream(file).pipe(res);
});

server.listen(0, '127.0.0.1', async () => {
  const url = `http://127.0.0.1:${server.address().port}/manifest.mpd`;
  const spawn = cp.spawn;
  cp.spawn = (bin, args, opts) => {
    if (path.dirname(bin) !== path.join(resources, 'bin')) throw new Error(`Not the bundled yt-dlp: ${bin}`);
    return spawn(bin, [...args.slice(0, -1), url], opts);
  };
  try {
    const { downloadMedia, DOWNLOADS_DIR } = require('../src/services/ytdlp');
    for (const [format, ext, expected] of [['720', '.mp4', 'audio,video'], ['mp3', '.mp3', 'audio']]) {
      await new Promise((resolve, reject) => downloadMedia('dQw4w9WgXcQ', format, null, resolve, reject));
      const files = fs.readdirSync(DOWNLOADS_DIR);
      const file = files.find(f => f.endsWith(ext));
      if (!file) throw new Error(`No ${ext} file, found: ${files.join(', ')}`);
      const streams = cp.execFileSync(tool('ffprobe'), ['-v', 'error', '-show_entries', 'stream=codec_type',
        '-of', 'csv=p=0', path.join(DOWNLOADS_DIR, file)], { encoding: 'utf8' }).split(/\s+/).filter(Boolean).sort().join(',');
      if (streams !== expected) throw new Error(`${file}: expected ${expected}, got ${streams}`);
      console.log(`OK ${format}: ${file} (${streams})`);
    }
    process.exit(0);
  } catch (err) {
    console.error(err);
    process.exit(1);
  }
});
