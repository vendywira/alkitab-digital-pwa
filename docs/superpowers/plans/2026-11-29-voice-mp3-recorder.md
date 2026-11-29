# Perekam Suara PCM → MP3 — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> **Catatan repo:** repo ini biasanya tidak auto-commit. Jalankan langkah
> commit hanya bila pengguna meminta.

**Goal:** Rekaman catatan suara disimpan sebagai MP3 CBR 48 kbps mono yang punya durasi dan seek akurat, menggantikan WebM hasil `MediaRecorder`.

**Architecture:** Dart tetap meminta mikrofon lewat `_openStream` (izin, timeout, pesan error). Modul JS `Mp3VoiceRecorder` membuat `AudioContext` + AudioWorklet yang mengalirkan PCM ke Web Worker; worker meng-encode inkremental dengan `lamejs` (vendored) dan mengembalikan satu `ArrayBuffer` MP3 saat stop. Pemutar tidak berubah karena MP3 CBR punya metadata durasi dan frame seekable.

**Tech Stack:** Flutter web (`dart:js_interop`), AudioWorklet, Web Worker, lamejs 1.2.1 (LGPL-3.0), IndexedDB (`idb_shim`), `just_audio`.

**Spec:** `docs/superpowers/specs/2026-11-29-voice-mp3-recorder-design.md`

---

## Peta file

| File | Aksi | Tanggung jawab |
| --- | --- | --- |
| `web/vendor/lame.min.js` | buat (vendor) | Encoder MP3, pinned 1.2.1 |
| `web/vendor/lame.LICENSE` | buat (vendor) | Teks lisensi LGPL-3.0 |
| `web/voice/mp3_encoder_core.js` | buat | Konversi Float32→Int16, blok 1152, hitung durasi |
| `web/voice/selfcheck.js` | buat | Cek mandiri Node untuk encoder |
| `web/voice/pcm-worklet.js` | buat | Ambil PCM dari audio graph |
| `web/voice/mp3-worker.js` | buat | Jembatan pesan ke core encoder |
| `web/voice/mp3_recorder.js` | buat | API global `Mp3VoiceRecorder.start(stream)` |
| `web/index.html` | ubah | Muat `voice/mp3_recorder.js` |
| `lib/core/services/media_capture_web.dart` | ubah | Rekaman suara pakai MP3; video tetap |

---

### Task 1: Vendor encoder lamejs

**Files:**
- Create: `web/vendor/lame.min.js`
- Create: `web/vendor/lame.LICENSE`

- [ ] **Step 1: Unduh encoder dan lisensi versi terkunci**

```bash
mkdir -p web/vendor
curl -fsSL https://unpkg.com/lamejs@1.2.1/lame.min.js -o web/vendor/lame.min.js
curl -fsSL https://unpkg.com/lamejs@1.2.1/LICENSE -o web/vendor/lame.LICENSE
```

- [ ] **Step 2: Verifikasi ukuran dan header**

Run: `wc -c web/vendor/lame.min.js && head -c 20 web/vendor/lame.min.js`
Expected: `156043 web/vendor/lame.min.js` (atau mendekati) dan awal file `function lamejs(){`.
Run: `head -1 web/vendor/lame.LICENSE`
Expected: baris berisi nama lisensi GNU Lesser General Public License.

- [ ] **Step 3: Commit (hanya bila diminta)**

```bash
git add web/vendor/lame.min.js web/vendor/lame.LICENSE
git commit -m "chore: vendor lamejs 1.2.1"
```

---

### Task 2: Encoder core + cek mandiri Node

**Files:**
- Create: `web/voice/selfcheck.js`
- Create: `web/voice/mp3_encoder_core.js`

- [ ] **Step 1: Tulis cek mandiri yang gagal karena core belum ada**

Create `web/voice/selfcheck.js`:

```js
#!/usr/bin/env node
'use strict';
const fs = require('fs');
const path = require('path');

const vendorSrc = fs.readFileSync(
  path.join(__dirname, '../vendor/lame.min.js'),
  'utf8',
);
const coreSrc = fs.readFileSync(path.join(__dirname, 'mp3_encoder_core.js'), 'utf8');

// Bundle browser mendefinisikan `function lamejs(){}` di scope fungsi.
const lamejs = new Function(vendorSrc + '\nreturn lamejs;')();
// Core memasang globalThis.Mp3EncoderCore.
new Function(coreSrc)();

function assert(cond, message) {
  if (!cond) {
    console.error('FAIL: ' + message);
    process.exit(1);
  }
}

const sampleRate = 48000;
const encoder = globalThis.Mp3EncoderCore.createEncoder({
  lame: lamejs,
  sampleRate,
  kbps: 48,
  mono: true,
});

// 1 detik nada 440 Hz, dikirim dalam blok 96 sample seperti dari worklet.
const block = new Float32Array(96);
for (let b = 0; b < 500; b++) {
  for (let i = 0; i < 96; i++) {
    const n = b * 96 + i;
    block[i] = Math.sin((2 * Math.PI * 440 * n) / sampleRate) * 0.3;
  }
  encoder.pushFloat(block);
}
const result = encoder.finish();
const bytes = new Uint8Array(result.buffer);

assert(bytes.length > 0, 'MP3 kosong');
assert(
  Math.abs(result.durationMs - 1000) <= 20,
  'durasi ' + result.durationMs + ' ms, harus ~1000 ms',
);
assert(
  bytes.length >= 5500 && bytes.length <= 8000,
  'ukuran ' + bytes.length + ' byte tidak sesuai 48 kbps ~1 detik',
);

let off = 0;
if (bytes[0] === 0x49 && bytes[1] === 0x44 && bytes[2] === 0x33) {
  off =
    10 +
    ((bytes[6] << 21) | (bytes[7] << 14) | (bytes[8] << 7) | bytes[9]);
}
while (off < bytes.length - 4 && !(bytes[off] === 0xff && (bytes[off + 1] & 0xe0) === 0xe0)) {
  off++;
}
assert(off < bytes.length - 4, 'tidak ada frame sync MP3');

// LAME menurunkan sample rate output ke 32 kHz saat bitrate 48 kbps mono.
const SAMPLE_RATES = [44100, 48000, 32000];
const BITRATES = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0];

let pos = off;
let frames = 0;
let sampleRateOut = 0;
while (pos + 4 <= bytes.length) {
  if (!(bytes[pos] === 0xff && (bytes[pos + 1] & 0xe0) === 0xe0)) break;
  const b1 = bytes[pos + 1];
  const b2 = bytes[pos + 2];
  const b3 = bytes[pos + 3];
  assert(((b1 >> 3) & 0x03) === 0x03, 'bukan MPEG-1');
  assert(((b1 >> 1) & 0x03) === 0x01, 'bukan Layer III');
  const brIdx = (b2 >> 4) & 0x0f;
  const srIdx = (b2 >> 2) & 0x03;
  const pad = (b2 >> 1) & 0x01;
  assert(brIdx === 3, 'bitrate index ' + brIdx + ', harus 48 kbps');
  assert(((b3 >> 6) & 0x03) === 3, 'bukan mono');
  sampleRateOut = SAMPLE_RATES[srIdx];
  const bitrate = BITRATES[brIdx];
  assert(sampleRateOut && bitrate, 'header frame tidak valid');
  pos += Math.floor((144 * bitrate * 1000) / sampleRateOut) + pad;
  frames++;
}
assert(frames > 0, 'tidak ada frame utuh');

const frameMs = (frames * 1152 * 1000) / sampleRateOut;
assert(
  Math.abs(frameMs - 1000) <= 100,
  'durasi frame ' + Math.round(frameMs) + ' ms, harus ~1000 ms',
);

console.log(
  'selfcheck OK: ' +
    bytes.length +
    ' byte, ' +
    result.durationMs +
    ' ms, ' +
    frames +
    ' frame, 48 kbps mono ' +
    sampleRateOut / 1000 +
    ' kHz',
);
```

- [ ] **Step 2: Jalankan, pastikan gagal**

Run: `node web/voice/selfcheck.js`
Expected: `Error: ENOENT ... mp3_encoder_core.js` (file belum ada).

- [ ] **Step 3: Implementasi core encoder**

Create `web/voice/mp3_encoder_core.js`:

```js
(function (global) {
  'use strict';

  const FRAME = 1152; // sample per frame MPEG-1 Layer III

  function floatTo16(input) {
    const out = new Int16Array(input.length);
    for (let i = 0; i < input.length; i++) {
      const s = input[i] < -1 ? -1 : input[i] > 1 ? 1 : input[i];
      out[i] = s < 0 ? s * 0x8000 : s * 0x7fff;
    }
    return out;
  }

  function createEncoder(options) {
    const lame = options.lame;
    const sampleRate = options.sampleRate;
    const mono = options.mono !== false;
    if (!lame || !lame.Mp3Encoder) {
      throw new Error('Encoder MP3 tidak tersedia.');
    }
    const encoder = new lame.Mp3Encoder(mono ? 1 : 2, sampleRate, options.kbps);
    const chunks = [];
    let carry = new Int16Array(0);
    let samples = 0;

    function pushInt16(input) {
      samples += input.length;
      let buf = input;
      if (carry.length) {
        buf = new Int16Array(carry.length + input.length);
        buf.set(carry, 0);
        buf.set(input, carry.length);
      }
      let off = 0;
      while (off + FRAME <= buf.length) {
        const out = encoder.encodeBuffer(buf.subarray(off, off + FRAME));
        if (out.length) chunks.push(new Uint8Array(out));
        off += FRAME;
      }
      carry = buf.slice(off);
    }

    function finish() {
      if (carry.length) {
        const out = encoder.encodeBuffer(carry);
        if (out.length) chunks.push(new Uint8Array(out));
        carry = new Int16Array(0);
      }
      const tail = encoder.flush();
      if (tail.length) chunks.push(new Uint8Array(tail));

      let total = 0;
      for (const chunk of chunks) total += chunk.length;
      const bytes = new Uint8Array(total);
      let p = 0;
      for (const chunk of chunks) {
        bytes.set(chunk, p);
        p += chunk.length;
      }
      return {
        buffer: bytes.buffer,
        durationMs: Math.round((samples * 1000) / sampleRate),
      };
    }

    return {
      pushFloat: function (input) {
        pushInt16(floatTo16(input));
      },
      finish: finish,
    };
  }

  global.Mp3EncoderCore = { createEncoder: createEncoder };
})(globalThis);
```

- [ ] **Step 4: Jalankan cek mandiri, pastikan lulus**

Run: `node web/voice/selfcheck.js`
Expected: `selfcheck OK: <5000-8000> byte, 1000 ms, <29> frame, 48 kbps mono 32 kHz`

- [ ] **Step 5: Commit (hanya bila diminta)**

```bash
git add web/voice/mp3_encoder_core.js web/voice/selfcheck.js
git commit -m "feat: encoder MP3 core dengan cek mandiri"
```

---

### Task 3: AudioWorklet + worker

**Files:**
- Create: `web/voice/pcm-worklet.js`
- Create: `web/voice/mp3-worker.js`

- [ ] **Step 1: Tulis worklet pengambil PCM**

Create `web/voice/pcm-worklet.js`:

```js
class PcmTap extends AudioWorkletProcessor {
  process(inputs) {
    const channel = inputs[0] && inputs[0][0];
    if (channel && channel.length) {
      const copy = new Float32Array(channel);
      this.port.postMessage(copy, [copy.buffer]);
    }
    return true;
  }
}

registerProcessor('pcm-tap', PcmTap);
```

- [ ] **Step 2: Tulis worker jembatan encoder**

Create `web/voice/mp3-worker.js`:

```js
importScripts('../vendor/lame.min.js', 'mp3_encoder_core.js');

let encoder = null;

self.onmessage = function (event) {
  const msg = event.data;
  if (msg.type === 'start') {
    encoder = Mp3EncoderCore.createEncoder({
      lame: lamejs,
      sampleRate: msg.sampleRate,
      kbps: 48,
      mono: true,
    });
    return;
  }
  if (msg.type === 'pcm' && encoder) {
    encoder.pushFloat(new Float32Array(msg.samples));
    return;
  }
  if (msg.type === 'stop' && encoder) {
    const result = encoder.finish();
    encoder = null;
    self.postMessage(
      { type: 'done', buffer: result.buffer, durationMs: result.durationMs },
      [result.buffer],
    );
  }
};
```

- [ ] **Step 3: Cek sintaks kedua file**

Run: `node --check web/voice/pcm-worklet.js && node --check web/voice/mp3-worker.js`
Expected: tanpa output, exit 0.

- [ ] **Step 4: Commit (hanya bila diminta)**

```bash
git add web/voice/pcm-worklet.js web/voice/mp3-worker.js
git commit -m "feat: worklet PCM dan worker encoder MP3"
```

---

### Task 4: Modul perekam JS

**Files:**
- Create: `web/voice/mp3_recorder.js`

- [ ] **Step 1: Tulis modul perekam**

Create `web/voice/mp3_recorder.js`:

```js
(function (global) {
  'use strict';

  const WORKLET = 'voice/pcm-worklet.js';
  const WORKER = 'voice/mp3-worker.js';

  function absolute(path) {
    return new URL(path, document.baseURI).toString();
  }

  async function start(stream) {
    const Ctx = global.AudioContext || global.webkitAudioContext;
    if (!Ctx) {
      throw new Error('Perekaman suara tidak didukung di browser ini.');
    }

    let ctx;
    try {
      // MP3 hanya mendukung sample rate tertentu; paksa 48 kHz bila browser
      // mengizinkannya, lalu pakai rate konteks sebagai fallback.
      ctx = new Ctx({ sampleRate: 48000, latencyHint: 'interactive' });
    } catch (_) {
      ctx = new Ctx();
    }
    if (ctx.state === 'suspended') {
      try {
        await ctx.resume();
      } catch (_) {}
    }
    if (!ctx.audioWorklet) {
      try { await ctx.close(); } catch (_) {}
      throw new Error(
        'Browser ini belum mendukung perekaman suara. Perbarui browser lalu ' +
          'coba lagi.',
      );
    }

    await ctx.audioWorklet.addModule(absolute(WORKLET));

    const worker = new Worker(absolute(WORKER));
    const source = ctx.createMediaStreamSource(stream);
    const tap = new AudioWorkletNode(ctx, 'pcm-tap', {
      numberOfInputs: 1,
      numberOfOutputs: 1,
      channelCount: 1,
    });
    const mute = ctx.createGain();
    mute.gain.value = 0;
    source.connect(tap);
    tap.connect(mute);
    mute.connect(ctx.destination);

    let finished = false;
    let rejectResult = null;
    const result = new Promise(function (resolve, reject) {
      rejectResult = reject;
      worker.onmessage = function (event) {
        if (event.data && event.data.type === 'done') {
          resolve({
            buffer: event.data.buffer,
            mime: 'audio/mpeg',
            durationMs: event.data.durationMs,
          });
        }
      };
    });

    worker.onerror = function (event) {
      const message = (event && event.message) || 'Encoder MP3 gagal.';
      if (rejectResult) rejectResult(new Error(message));
    };

    worker.postMessage({ type: 'start', sampleRate: ctx.sampleRate });
    tap.port.onmessage = function (event) {
      if (finished) return;
      worker.postMessage({ type: 'pcm', samples: event.data }, [
        event.data.buffer,
      ]);
    };

    function teardown() {
      finished = true;
      try { source.disconnect(); } catch (_) {}
      try { tap.disconnect(); } catch (_) {}
      try { mute.disconnect(); } catch (_) {}
      try { worker.terminate(); } catch (_) {}
      try { ctx.close(); } catch (_) {}
    }

    return {
      stop: function () {
        if (finished) return Promise.resolve(null);
        worker.postMessage({ type: 'stop' });
        return result.finally(teardown);
      },
      cancel: function () {
        teardown();
        return Promise.resolve();
      },
    };
  }

  global.Mp3VoiceRecorder = { start: start };
})(globalThis);
```

- [ ] **Step 2: Cek sintaks**

Run: `node --check web/voice/mp3_recorder.js`
Expected: tanpa output, exit 0.

- [ ] **Step 3: Commit (hanya bila diminta)**

```bash
git add web/voice/mp3_recorder.js
git commit -m "feat: modul perekam suara MP3"
```

---

### Task 5: Muat modul di halaman

**Files:**
- Modify: `web/index.html` (dekat baris 224-259, sebelum `</body>`)

- [ ] **Step 1: Sisipkan tag script**

Di `web/index.html`, tambahkan tepat sebelum `</body>`:

```html
  <script src="voice/mp3_recorder.js" defer></script>
```

- [ ] **Step 2: Verifikasi tag ada sekali**

Run: `grep -c 'voice/mp3_recorder.js' web/index.html`
Expected: `1`

- [ ] **Step 3: Commit (hanya bila diminta)**

```bash
git add web/index.html
git commit -m "feat: muat modul perekam suara MP3"
```

---

### Task 6: Dart — jalur rekam suara memakai MP3

**Files:**
- Modify: `lib/core/services/media_capture_web.dart:55-59` (fungsi pembuka)
- Modify: `lib/core/services/media_capture_web.dart:140-215` (`_startRecording` jadi video saja)

- [ ] **Step 1: Tambah tipe interop dan ganti `startVoiceRecording`**

Ganti blok:

```dart
Future<CaptureSession?> startVoiceRecording() =>
    _startRecording(kind: MediaKind.voice);
```

dengan:

```dart
Future<CaptureSession?> startVoiceRecording() => _startMp3Recording();

@JS('Mp3VoiceRecorder.start')
external JSPromise<JSObject> _mp3Start(web.MediaStream stream);

extension type _Mp3Recording._(JSObject _) implements JSObject {
  external JSPromise<JSObject> stop();
  external JSPromise<JSAny?> cancel();
}

extension type _Mp3Result._(JSObject _) implements JSObject {
  external JSArrayBuffer get buffer;
  external int get durationMs;
}

Future<CaptureSession?> _startMp3Recording() async {
  if (!web.window.isSecureContext) {
    throw const CaptureException(
      'Perekaman hanya berjalan di HTTPS atau localhost. Buka aplikasi lewat '
      'alamat https:// atau http://localhost.',
    );
  }
  final stream = await _openStream(video: false, audio: true);
  if (stream.getAudioTracks().toDart.isEmpty) {
    _stopStream(stream);
    throw const CaptureException('Mikrofon tidak terdeteksi.');
  }
  final startedAt = DateTime.now();
  try {
    final rec = await _mp3Start(
      stream,
    ).toDart.timeout(const Duration(seconds: 15));
    return _Mp3Session(_Mp3Recording._(rec), stream, startedAt);
  } on TimeoutException {
    _stopStream(stream);
    throw const CaptureException(
      'Perekam suara gagal dimulai. Tutup aplikasi lain yang memakai mikrofon '
      'lalu coba lagi.',
    );
  } catch (e) {
    _stopStream(stream);
    throw CaptureException(_voiceStartMessage(e));
  }
}

class _Mp3Session implements CaptureSession {
  _Mp3Session(this._rec, this._stream, this.startedAt);

  final _Mp3Recording _rec;
  final web.MediaStream _stream;
  @override
  final DateTime startedAt;
  bool _done = false;

  @override
  Future<CapturedMedia?> stop() async {
    if (_done) return null;
    _done = true;
    try {
      final raw = await _rec.stop().toDart.timeout(
        const Duration(seconds: 30),
      );
      final result = _Mp3Result._(raw);
      final bytes = result.buffer.toDart.asUint8List();
      if (bytes.isEmpty) return null;
      return CapturedMedia(
        bytes: bytes,
        name: 'voice-${startedAt.millisecondsSinceEpoch}.mp3',
        mime: 'audio/mpeg',
        durationMs: result.durationMs,
      );
    } on TimeoutException {
      throw const CaptureException(
        'Penyimpanan rekaman terlalu lama. Coba rekam lebih pendek.',
      );
    } finally {
      _stopStream(_stream);
    }
  }

  @override
  void cancel() {
    if (_done) return;
    _done = true;
    unawaited(_rec.cancel().toDart.catchError((Object _) => null));
    _stopStream(_stream);
  }
}

String _voiceStartMessage(Object error) {
  final text = error.toString();
  if (text.contains('NotAllowedError') || text.contains('Permission')) {
    return 'Izin mikrofon ditolak. Ketuk ikon kunci di address bar, izinkan '
        'mikrofon, lalu coba lagi.';
  }
  if (text.contains('NotFoundError') || text.contains('DevicesNotFound')) {
    return 'Mikrofon tidak ditemukan di perangkat ini.';
  }
  if (text.contains('NotReadableError') || text.contains('TrackStartError')) {
    return 'Mikrofon sedang dipakai aplikasi lain. Tutup aplikasi itu lalu '
        'coba lagi.';
  }
  // Pesan dari modul JS sudah berbahasa Indonesia.
  if (text.contains('mendukung')) {
    return text.replaceFirst(RegExp(r'^Error:\s*'), '');
  }
  return 'Tidak bisa memulai perekaman suara: $text';
}
```

- [ ] **Step 2: Sederhanakan `_startRecording` jadi khusus video**

Ganti awal fungsi dan pemanggilan video:

```dart
Future<CaptureSession?> startVideoRecording() =>
    _startRecording(kind: MediaKind.video);
```

menjadi:

```dart
Future<CaptureSession?> startVideoRecording() => _startRecording();
```

Lalu di fungsi `_startRecording`, ubah signature dan hapus cabang audio:

```dart
Future<CaptureSession?> _startRecording() async {
  if (!web.window.isSecureContext) {
    throw const CaptureException(
      'Perekaman hanya berjalan di HTTPS atau localhost. Buka aplikasi lewat '
      'alamat https:// atau http://localhost.',
    );
  }
  const candidates = [
    'video/webm;codecs=vp9,opus',
    'video/webm;codecs=vp8,opus',
    'video/webm',
    'video/mp4',
  ];
  final mime = candidates.firstWhere(
    (type) => web.MediaRecorder.isTypeSupported(type),
    orElse: () => '',
  );
  if (mime.isEmpty) {
    throw const CaptureException(
      'Browser ini tidak mendukung perekaman video. Coba Chrome, Edge, atau '
      'Safari terbaru.',
    );
  }

  final stream = await _openStream(video: true, audio: true);
  if (stream.getAudioTracks().toDart.isEmpty) {
    _stopStream(stream);
    throw const CaptureException('Mikrofon tidak terdeteksi.');
  }
  if (stream.getVideoTracks().toDart.isEmpty) {
    _stopStream(stream);
    throw const CaptureException('Kamera tidak terdeteksi.');
  }

  try {
    final chunks = <web.Blob>[];
    final recorder = web.MediaRecorder(
      stream,
      web.MediaRecorderOptions(mimeType: mime),
    );
    final session = _RecorderSession(
      stream: stream,
      recorder: recorder,
      chunks: chunks,
      kind: MediaKind.video,
      mime: mime,
      startedAt: DateTime.now(),
    );
    recorder.ondataavailable = ((web.BlobEvent event) {
      if (event.data.size > 0) chunks.add(event.data);
    }).toJS;
    recorder.onerror = ((web.Event _) {
      session.markFailed(
        'Perekaman berhenti karena masalah perangkat. Coba mulai lagi.',
      );
    }).toJS;
    recorder.start(500);
    return session;
  } catch (_) {
    _stopStream(stream);
    throw const CaptureException(
      'Tidak bisa memulai perekaman. Tutup aplikasi lain yang memakai '
      'mikrofon/kamera lalu coba lagi.',
    );
  }
}
```

- [ ] **Step 3: Format dan analisis**

Run: `dart format lib/core/services/media_capture_web.dart`
Run: `flutter analyze`
Expected: 0 error; info lint lama boleh tetap ada.

- [ ] **Step 4: Jalankan test suite**

Run: `flutter test`
Expected: semua test lulus (baseline 144), exit 0.

- [ ] **Step 5: Commit (hanya bila diminta)**

```bash
git add lib/core/services/media_capture_web.dart
git commit -m "feat: rekaman suara catatan memakai MP3 seekable"
```

---

### Task 7: Verifikasi build dan browser

**Files:** tidak ada perubahan kode.

- [ ] **Step 1: Build web (aset `web/` ikut tersalin)**

Run: `flutter build web --release`
Expected: `✓ Built build/web`, dan `ls build/web/voice/` menampilkan `mp3_recorder.js mp3_encoder_core.js mp3-worker.js pcm-worklet.js selfcheck.js`.

- [ ] **Step 2: Jalankan di Chrome**

Run: `flutter run -d chrome`
Lalu uji manual:
1. Buat catatan, lampirkan **Rekam suara**, rekam ±10 detik, tekan Selesai.
2. Tekan play → audio berbunyi; geser slider ke tengah saat diputar → audio melanjutkan dari posisi baru, bukan sunyi.
3. Biarkan sampai selesai, tekan play lagi → mulai dari awal (0:00), timeline bergerak.
4. Buka catatan lama yang berisi WebM → masih bisa diputar.

- [ ] **Step 3: Pastikan file benar-benar MP3**

Di DevTools → Application → IndexedDB → `alkitab_media` → `files`, buka entri `attach_*_voice-*.mp3`.
Expected: nama key berakhiran `.mp3`, ukuran ±0,36 MB/menit, byte awal `49 44 33` (ID3) atau `FF FB`.

- [ ] **Step 4: Cek mandiri encoder sekali lagi**

Run: `node web/voice/selfcheck.js`
Expected: `selfcheck OK: ...`

- [ ] **Step 5: Commit (hanya bila diminta)**

```bash
git add -A
git commit -m "test: verifikasi perekaman MP3 di browser"
```

---

## Catatan implementasi

- `selfcheck.js` ikut tersalin ke `build/web/voice/` tetapi tidak dirujuk
  halaman; biarkan agar mudah dijalankan manual setelah build.
- `patchWebmDuration` tidak dihapus: rekaman lama tetap membutuhkannya.
- Jika kelak rilis native, `media_capture_stub.dart` perlu implementasi rekam
  sendiri; format MP3 yang dipilih sudah didukung iOS/Android.
