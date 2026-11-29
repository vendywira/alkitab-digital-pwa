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
