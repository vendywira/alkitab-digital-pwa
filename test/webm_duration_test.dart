import 'dart:typed_data';

import 'package:alkitab_pwa/core/services/webm_duration.dart';
import 'package:flutter_test/flutter_test.dart';

/// Membangun WebM minimal mirip keluaran MediaRecorder: header + Segment
/// (ukuran tak diketahui) + Info (TimestampScale, tanpa Duration) + Cluster.
Uint8List _fixture({Uint8List? durationChild, bool withSeekHead = false}) {
  final ts = Uint8List.fromList([
    0x2A, 0xD7, 0xB1, 0x83, 0x0F, 0x42, 0x40, // scale = 1_000_000
    0x4D, 0x80, 0x81, 0x61, // MuxingApp "a"
    0x57, 0x41, 0x81, 0x62, // WritingApp "b"
  ]);
  final infoContent = BytesBuilder()
    ..add(ts)
    ..add(durationChild ?? Uint8List(0));
  final infoBytes = infoContent.takeBytes();
  final info = BytesBuilder()
    ..add([0x15, 0x49, 0xA9, 0x66])
    ..add(_size(infoBytes.length))
    ..add(infoBytes);

  final cluster = Uint8List.fromList([0x1F, 0x43, 0xB6, 0x75, 0x82, 0x00, 0x00]);
  final seekHead = Uint8List.fromList([0x11, 0x4D, 0x9B, 0x74, 0x80]);

  final segBody = BytesBuilder()
    ..add(withSeekHead ? seekHead : Uint8List(0))
    ..add(info.takeBytes())
    ..add(cluster);

  final out = BytesBuilder()
    ..add([0x1A, 0x45, 0xDF, 0xA3, 0x80]) // EBML header, kosong
    ..add([0x18, 0x53, 0x80, 0x67]) // Segment id
    ..add([0x01, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]) // unknown size
    ..add(segBody.takeBytes());
  return out.takeBytes();
}

Uint8List _size(int v) {
  for (var len = 1; len <= 8; len++) {
    if (v < (1 << (7 * len)) - 1) {
      final out = Uint8List(len);
      var x = v;
      for (var i = len - 1; i >= 0; i--) {
        out[i] = x & 0xFF;
        x >>= 8;
      }
      out[0] |= 0x80 >> (len - 1);
      return out;
    }
  }
  throw ArgumentError(v);
}

/// Parser independen untuk memeriksa hasil patch.
({double? duration, int infoSize, Uint8List tail}) _parse(Uint8List b) {
  var pos = 0;
  int readVint(int at) {
    final first = b[at];
    var len = 1;
    while (len <= 8 && (first & (0x80 >> (len - 1))) == 0) {
      len++;
    }
    var value = first & (0xFF >> len);
    for (var i = 1; i < len; i++) {
      value = (value << 8) | b[at + i];
    }
    return value;
  }

  int sizeLen(int at) {
    final first = b[at];
    var len = 1;
    while (len <= 8 && (first & (0x80 >> (len - 1))) == 0) {
      len++;
    }
    return len;
  }

  // lewati EBML header
  pos = 4 + sizeLen(4);
  expect(b.sublist(pos, pos + 4), [0x18, 0x53, 0x80, 0x67]);
  pos += 4;
  final segSizeLen = sizeLen(pos);
  pos += segSizeLen; // ukuran tak diketahui (tak dipakai)
  // lewati info id
  expect(b.sublist(pos, pos + 4), [0x15, 0x49, 0xA9, 0x66]);
  pos += 4;
  final infoSize = readVint(pos);
  final infoDataStart = pos + sizeLen(pos);
  final infoEnd = infoDataStart + infoSize;
  // parse children
  var q = infoDataStart;
  double? dur;
  while (q < infoEnd) {
    final id2 = b[q];
    if (id2 == 0x44) {
      final len = sizeLen(q + 2);
      final dStart = q + 2 + len;
      final dBytes = ByteData.sublistView(b, dStart, dStart + 8);
      dur = dBytes.getFloat64(0, Endian.big);
      q = dStart + 8;
    } else {
      final idLen = id2 == 0x2A ? 3 : 2;
      final szPos = q + idLen;
      final sLen = sizeLen(szPos);
      final s = readVint(szPos);
      q = szPos + sLen + s;
    }
  }
  return (duration: dur, infoSize: infoSize, tail: b.sublist(infoEnd));
}

void main() {
  test('menyisipkan Duration ke Info yang belum punya', () {
    final src = _fixture();
    final out = patchWebmDuration(src, const Duration(milliseconds: 1500));
    final parsed = _parse(out);
    expect(parsed.duration, 1500.0); // ticks = ms, scale 1e6
    expect(parsed.tail.sublist(0, 4), [0x1F, 0x43, 0xB6, 0x75]); // cluster utuh
    expect(out.length, src.length + 11); // elemen Duration 11 byte
  });

  test('idempoten: patch ulang tidak mengubah byte', () {
    final src = _fixture();
    final once = patchWebmDuration(src, const Duration(seconds: 2));
    final twice = patchWebmDuration(once, const Duration(seconds: 2));
    expect(twice, once);
  });

  test('menimpa Duration yang sudah ada tanpa mengubah ukuran', () {
    final existing = Uint8List(11);
    existing[0] = 0x44;
    existing[1] = 0x89;
    existing[2] = 0x88;
    final src = _fixture(durationChild: existing);
    final out = patchWebmDuration(src, const Duration(milliseconds: 2000));
    final parsed = _parse(out);
    expect(parsed.duration, 2000.0);
    expect(out.length, src.length); // tidak ada byte ditambah
  });

  test('durasi nol / bytes rusak dikembalikan apa adanya', () {
    final src = _fixture();
    expect(patchWebmDuration(src, Duration.zero), src);

    final junk = Uint8List.fromList([1, 2, 3, 4, 5]);
    expect(patchWebmDuration(junk, const Duration(seconds: 1)), junk);
  });

  test('SeekHead hadir -> tak menyisipkan (hindari geser offset indeks)', () {
    final src = _fixture(withSeekHead: true);
    expect(patchWebmDuration(src, const Duration(seconds: 1)), src);
  });
}
