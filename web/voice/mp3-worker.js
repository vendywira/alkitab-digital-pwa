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
