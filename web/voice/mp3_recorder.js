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
