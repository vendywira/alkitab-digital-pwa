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
