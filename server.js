/**
 * Mesin Krayon Studio — Localhost Server (Node.js + Express + FFmpeg ProRes 422)
 * Serves all existing studio tabs + Three.js Paranada 3D module, and provides
 * deterministic frame-by-frame offline rendering to Apple ProRes 422 (.mov)
 * and Alpha PNG Sequences at 3996x2160 @ 25 fps.
 */

const express = require('express');
const path = require('path');
const fs = require('fs');
const { spawn, execFile } = require('child_process');

const app = express();
const ROOT = __dirname;
const RENDERS_DIR = path.join(ROOT, 'renders');
fs.mkdirSync(RENDERS_DIR, { recursive: true });

const PORT = parseInt(process.env.PORT || '8787', 10);

app.use(express.json({ limit: '10mb' }));

// Redirect legacy single-file URL to the live Express studio app
app.get('/Mesin-Krayon-Studio.html', (_req, res) => {
  res.redirect(302, '/');
});

// Serve Three.js locally (zero external CDN dependency)
app.use('/vendor/three', express.static(path.join(ROOT, 'node_modules', 'three')));
// Serve rendered outputs for download
app.use('/renders', express.static(RENDERS_DIR));
// Serve main studio files with strict no-store so Brave/Chrome never serve stale cache
app.use(express.static(ROOT, {
  etag: false,
  setHeaders(res) {
    res.setHeader('Cache-Control', 'no-store, no-cache, must-revalidate');
  },
}));

// Active FFmpeg render jobs
const jobs = new Map();

function checkFfmpeg() {
  return new Promise((resolve) => {
    execFile('ffmpeg', ['-version'], { timeout: 4000 }, (err, stdout) => {
      if (err) {
        resolve({ available: false, version: null, error: err.message });
      } else {
        const firstLine = (stdout || '').split(/\r?\n/)[0] || 'ffmpeg detected';
        resolve({ available: true, version: firstLine.trim(), error: null });
      }
    });
  });
}

function sanitizeBaseName(name) {
  return String(name || 'paranada-3d')
    .replace(/[^a-zA-Z0-9_-]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 60) || 'paranada-3d';
}

// 1. Health & FFmpeg validation endpoint
app.get('/api/health', async (_req, res) => {
  const ff = await checkFfmpeg();
  res.json({
    ok: true,
    ffmpeg: ff.available,
    ffmpegVersion: ff.version,
    ffmpegError: ff.error,
    outputDir: RENDERS_DIR,
  });
});

// 2. Start deterministic offline render job (ProRes 422 .mov or PNG Sequence)
app.post('/api/render/start', async (req, res) => {
  const {
    mode = 'prores', // 'prores' | 'png_seq'
    width = 3996,
    height = 2160,
    fps = 25,
    totalFrames = 50,
    filename = 'paranada-3d',
    passSuffix = '', // '' | '_FRONT' | '_BACK'
  } = req.body || {};

  const safeBase = sanitizeBaseName(filename);
  const safeSuffix = String(passSuffix || '').replace(/[^a-zA-Z0-9_-]/g, '');
  const stamp = new Date().toISOString().replace(/[:.]/g, '-').slice(0, 19);
  const jobId = `job_${Date.now()}_${Math.random().toString(36).slice(2, 7)}`;

  if (mode === 'png_seq') {
    const seqFolderName = `${safeBase}${safeSuffix}_${stamp}_png_seq`;
    const seqDir = path.join(RENDERS_DIR, seqFolderName);
    fs.mkdirSync(seqDir, { recursive: true });
    jobs.set(jobId, {
      id: jobId,
      mode: 'png_seq',
      seqDir,
      seqFolderName,
      totalFrames,
      framesWritten: 0,
      cancelled: false,
    });
    return res.json({ ok: true, jobId, outputDir: seqDir });
  }

  // ProRes 422 mode: validate FFmpeg first
  const ff = await checkFfmpeg();
  if (!ff.available) {
    return res.status(500).json({
      ok: false,
      error: 'FFmpeg tidak ditemukan di PATH sistem. Install FFmpeg (winget install Gyan.FFmpeg) lalu restart server.',
    });
  }

  const outFileName = `${safeBase}${safeSuffix}_${stamp}.mov`;
  const outPath = path.join(RENDERS_DIR, outFileName);

  const args = [
    '-y',
    '-f', 'image2pipe',
    '-vcodec', 'png',
    '-framerate', String(fps),
    '-i', 'pipe:0',
    '-s', `${width}x${height}`,
    '-c:v', 'prores_ks',
    '-profile:v', '2',
    '-vendor', 'apl0',
    '-bits_per_mb', '8000',
    '-pix_fmt', 'yuv422p10le',
    '-movflags', '+faststart',
    outPath,
  ];

  const proc = spawn('ffmpeg', args, { stdio: ['pipe', 'ignore', 'pipe'] });
  let stderrLog = '';
  proc.stderr.on('data', (chunk) => {
    stderrLog += chunk.toString();
    if (stderrLog.length > 6000) stderrLog = stderrLog.slice(-6000);
  });

  const exitPromise = new Promise((resolve) => {
    proc.on('close', (code) => resolve({ code, stderrLog }));
    proc.on('error', (err) => resolve({ code: -1, stderrLog: err.message }));
  });

  jobs.set(jobId, {
    id: jobId,
    mode: 'prores',
    proc,
    exitPromise,
    outPath,
    outFileName,
    width,
    height,
    fps,
    totalFrames,
    framesWritten: 0,
    cancelled: false,
  });

  res.json({ ok: true, jobId, fileName: outFileName, outputPath: outPath });
});

// 3. Receive single PNG frame (deterministic order, with backpressure)
app.post(
  '/api/render/frame/:jobId/:frameIndex',
  express.raw({ type: 'application/octet-stream', limit: '60mb' }),
  async (req, res) => {
    const job = jobs.get(req.params.jobId);
    if (!job) return res.status(404).json({ ok: false, error: 'Render job tidak ditemukan.' });
    if (job.cancelled) return res.status(409).json({ ok: false, error: 'Render dibatalkan.' });

    const buf = req.body;
    if (!Buffer.isBuffer(buf) || buf.length < 32) {
      return res.status(400).json({ ok: false, error: 'Data frame PNG tidak valid.' });
    }

    const idx = parseInt(req.params.frameIndex, 10) || job.framesWritten;
    try {
      if (job.mode === 'png_seq') {
        const frameFile = path.join(job.seqDir, `frame_${String(idx + 1).padStart(5, '0')}.png`);
        await fs.promises.writeFile(frameFile, buf);
      } else {
        const ok = job.proc.stdin.write(buf);
        if (!ok) {
          await new Promise((resolve) => job.proc.stdin.once('drain', resolve));
        }
      }
      job.framesWritten++;
      res.json({ ok: true, frameIndex: idx, framesWritten: job.framesWritten });
    } catch (err) {
      res.status(500).json({ ok: false, error: `Gagal menulis frame ${idx}: ${err.message}` });
    }
  }
);

// 4. Finalize render job
app.post('/api/render/finish/:jobId', async (req, res) => {
  const job = jobs.get(req.params.jobId);
  if (!job) return res.status(404).json({ ok: false, error: 'Render job tidak ditemukan.' });

  try {
    if (job.mode === 'png_seq') {
      jobs.delete(job.id);
      return res.json({
        ok: true,
        mode: 'png_seq',
        framesWritten: job.framesWritten,
        outputPath: job.seqDir,
        folderName: job.seqFolderName,
      });
    }

    job.proc.stdin.end();
    const { code, stderrLog } = await job.exitPromise;
    jobs.delete(job.id);

    if (job.cancelled) {
      return res.status(409).json({ ok: false, error: 'Render dibatalkan oleh pengguna.' });
    }
    if (code !== 0) {
      return res.status(500).json({
        ok: false,
        error: `FFmpeg gagal (exit code ${code}): ${stderrLog.slice(-400)}`,
      });
    }

    const stat = fs.statSync(job.outPath);
    res.json({
      ok: true,
      mode: 'prores',
      framesWritten: job.framesWritten,
      fileName: job.outFileName,
      outputPath: job.outPath,
      downloadUrl: `/renders/${encodeURIComponent(job.outFileName)}`,
      sizeBytes: stat.size,
    });
  } catch (err) {
    jobs.delete(job.id);
    res.status(500).json({ ok: false, error: err.message });
  }
});

// 5. Cancel render job
app.post('/api/render/cancel/:jobId', (req, res) => {
  const job = jobs.get(req.params.jobId);
  if (!job) return res.json({ ok: true });
  job.cancelled = true;
  if (job.proc) {
    try { job.proc.kill('SIGKILL'); } catch (_) {}
  }
  if (job.outPath && fs.existsSync(job.outPath)) {
    setTimeout(() => {
      try { fs.unlinkSync(job.outPath); } catch (_) {}
    }, 300);
  }
  jobs.delete(job.id);
  res.json({ ok: true });
});

const server = app.listen(PORT, '127.0.0.1', () => {
  console.log('==========================================================');
  console.log(`  Mesin Krayon Studio + Paranada 3D berjalan di:`);
  console.log(`  http://localhost:${PORT}/`);
  console.log(`  Folder output render: ${RENDERS_DIR}`);
  console.log('==========================================================');
});

server.on('error', (err) => {
  if (err.code === 'EADDRINUSE') {
    console.error(`[ERROR] Port ${PORT} sudah dipakai program lain (mungkin server studio sudah berjalan).`);
    console.error(`        Buka http://localhost:${PORT}/ di browser, atau tutup jendela server lama lalu coba lagi.`);
  } else {
    console.error('[ERROR] Server gagal menyala:', err.message);
  }
  process.exit(1);
});
