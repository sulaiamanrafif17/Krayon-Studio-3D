# Mesin Krayon Studio

Studio animasi 2D/3D berbasis web & local render server untuk membuat aset bergaya krayon anak, kombinasi not balok, animasi pita paranada 3D, serta ekspor video offline berkualitas tinggi (**ProRes 422 `.mov` 3996×2160 @ 25fps**).

## Fitur Utama

- **Mesin Krayon Instan**: Generator aset prosedural dari brief singkat Bahasa Indonesia, termasuk style **Crayon Kids Drawing (Arsiran Anak)** dengan dasar kertas putih `#FFFDF7` anti-spill, arsiran zig-zag lilin berpori, palet hangat, dan sinkronisasi *Stop-Motion Line Boil (8fps)*.
- **Kustom Not Balok**: Penyusun 1–5 simbol not balok dengan warna `#HEX` per simbol dan tata letak fleksibel.
- **Paranada 3D (Three.js / WebGL)**: Pita paranada 3D interaktif berbasis `CatmullRomCurve3` dengan efek *Luminous White*, kontrol **Mirroring & Latency** (`Mirror X`, `Mirror Y`, `Double Helix 180°`, *Sync Beat* / detik), serta **Z-Depth Split** (*Full*, *Front Pass*, *Back Pass*).
- **Mode AI (Gemini) & Upload PNG**: Generate aset via Gemini API (API key dimasukkan langsung di UI browser) atau impor gambar PNG lokal.
- **Export Offline Deterministik**: Render frame-by-frame tanpa *frame drop* ke **Apple ProRes 422 (`.mov`)** hingga **3996×2160 @ 25fps** melalui FFmpeg lokal, selain ekspor MP4/WebM greenscreen dan PNG Still 4K.

## Prasyarat Sistem

- **Node.js** (v18+ disarankan)
- **FFmpeg** terpasang dan tersedia di `PATH` sistem (untuk ekspor ProRes 422 `.mov`)

## Instalasi & Menjalankan

```bash
npm install
npm start
```

Atau di Windows, klik dua kali `start-studio.bat` untuk menyalakan server lokal dan membuka browser otomatis di:

`http://localhost:8787`
