import 'dart:typed_data';

/// Menyisipkan durasi ke header WebM (Matroska) hasil `MediaRecorder`.
///
/// `MediaRecorder` tidak menulis elemen `Duration`, jadi browser melaporkan
/// durasi `Infinity`/tak diketahui. Akibatnya `just_audio` tak pernah mencapai
/// state `ready`: timeline beku dan seek diabaikan. Menambahkan `Duration`
/// membuat durasi & seek berfungsi.
///
/// Aman: bila struktur tak dikenali, kembalikan [bytes] apa adanya. Bytes asli
/// tidak pernah diubah (patcher bekerja di salinan).
Uint8List patchWebmDuration(Uint8List bytes, Duration duration) {
  if (duration <= Duration.zero) return bytes;
  try {
    return _patch(bytes, duration) ?? bytes;
  } catch (_) {
    return bytes;
  }
}

const _segmentId = [0x18, 0x53, 0x80, 0x67];
const _infoId = [0x15, 0x49, 0xA9, 0x66];
const _durationId = [0x44, 0x89];
const _timestampScaleId = [0x2A, 0xD7, 0xB1];
const _seekHeadId = [0x11, 0x4D, 0x9B, 0x74];
const _cuesId = [0x1C, 0x53, 0xBB, 0x6B];

class _El {
  const _El(this.idStart, this.idLen, this.sizeLen, this.size);
  final int idStart, idLen, sizeLen;
  final int size; // < 0 berarti ukuran tak diketahui.
  int get dataStart => idStart + idLen + sizeLen;
  int get dataEnd => size < 0 ? -1 : dataStart + size;
}

Uint8List? _patch(Uint8List b, Duration duration) {
  final segment = _findTopLevel(b, _segmentId);
  if (segment == null || segment.size >= 0 && segment.dataEnd > b.length) {
    return null;
  }
  final segEnd = segment.size < 0 ? b.length : segment.dataEnd;

  var hasIndex = false;
  _El? info;
  var p = segment.dataStart;
  while (p < segEnd) {
    final el = _readEl(b, p, segEnd);
    if (el == null) return null;
    if (_idEq(b, el, _infoId)) {
      info = el;
      break;
    }
    if (_idEq(b, el, _seekHeadId) || _idEq(b, el, _cuesId)) hasIndex = true;
    if (el.size < 0) return null;
    p = el.dataEnd;
  }
  if (info == null || info.size < 0) return null;

  var scale = 1000000;
  _El? existing;
  var q = info.dataStart;
  while (q < info.dataEnd) {
    final el = _readEl(b, q, info.dataEnd);
    if (el == null || el.size < 0) return null;
    if (_idEq(b, el, _timestampScaleId) && el.size > 0 && el.size <= 8) {
      final s = _readUint(b, el.dataStart, el.size);
      if (s > 0) scale = s;
    } else if (_idEq(b, el, _durationId)) {
      existing = el;
    }
    q = el.dataEnd;
  }

  final ticks = (duration.inMicroseconds * 1000) / scale;

  if (existing != null) {
    if (existing.size != 4 && existing.size != 8) return null;
    final view = ByteData.sublistView(
      b,
      existing.dataStart,
      existing.dataStart + existing.size,
    );
    final current = existing.size == 8
        ? view.getFloat64(0, Endian.big)
        : view.getFloat32(0, Endian.big);
    if (current == ticks) return b; // sudah benar, biar idempoten.
    final out = Uint8List.fromList(b);
    final outView = ByteData.sublistView(
      out,
      existing.dataStart,
      existing.dataStart + existing.size,
    );
    if (existing.size == 8) {
      outView.setFloat64(0, ticks, Endian.big);
    } else {
      outView.setFloat32(0, ticks, Endian.big);
    }
    return out;
  }

  // Menambah byte akan menggeser offset indeks → jangan bila ada SeekHead/Cues.
  if (hasIndex) return null;

  final durEl = Uint8List(11);
  durEl[0] = 0x44;
  durEl[1] = 0x89;
  durEl[2] = 0x88; // ukuran 8.
  ByteData.sublistView(durEl).setFloat64(3, ticks, Endian.big);

  final newInfo = BytesBuilder(copy: false)
    ..add(b.sublist(info.idStart, info.idStart + info.idLen))
    ..add(_encodeSize(info.size + durEl.length))
    ..add(b.sublist(info.dataStart, info.dataEnd))
    ..add(durEl);
  final newInfoBytes = newInfo.takeBytes();
  final delta =
      newInfoBytes.length - (info.idLen + info.sizeLen + info.size);

  final body = BytesBuilder(copy: false)
    ..add(b.sublist(segment.dataStart, info.idStart))
    ..add(newInfoBytes)
    ..add(b.sublist(info.dataEnd, segEnd));
  final bodyBytes = body.takeBytes();

  final segSizeBytes = segment.size < 0
      ? b.sublist(segment.idStart + segment.idLen, segment.dataStart)
      : _encodeSize(segment.size + delta);

  final out = BytesBuilder(copy: false)
    ..add(b.sublist(0, segment.idStart + segment.idLen))
    ..add(segSizeBytes)
    ..add(bodyBytes)
    ..add(b.sublist(segEnd));
  return out.takeBytes();
}

_El? _findTopLevel(Uint8List b, List<int> id) {
  var pos = 0;
  while (pos < b.length) {
    final el = _readEl(b, pos, b.length);
    if (el == null) return null;
    if (_idEq(b, el, id)) return el;
    if (el.size < 0) return null;
    pos = el.dataEnd;
  }
  return null;
}

_El? _readEl(Uint8List b, int pos, int limit) {
  if (pos < 0 || pos >= limit) return null;
  final idLen = _vintLen(b[pos]);
  if (idLen < 1 || pos + idLen >= limit) return null;
  final sizePos = pos + idLen;
  final (sLen, sVal, unknown) = _readSize(b, sizePos);
  final dataStart = sizePos + sLen;
  if (dataStart > limit) return null;
  final size = unknown ? -1 : sVal;
  if (size >= 0 && dataStart + size > limit) return null;
  return _El(pos, idLen, sLen, size);
}

int _vintLen(int first) {
  for (var i = 0; i < 8; i++) {
    if ((first & (0x80 >> i)) != 0) return i + 1;
  }
  return 0;
}

(int, int, bool) _readSize(Uint8List b, int pos) {
  if (pos >= b.length) throw const FormatException('size di luar batas');
  final first = b[pos];
  final len = _vintLen(first);
  if (len < 1 || pos + len > b.length) {
    throw const FormatException('VINT ukuran tidak valid');
  }
  final mask = 0xFF >> len;
  var value = first & mask;
  var allOnes = value == mask;
  for (var i = 1; i < len; i++) {
    final byte = b[pos + i];
    if (byte != 0xFF) allOnes = false;
    value = (value << 8) | byte;
  }
  return (len, value, allOnes);
}

Uint8List _encodeSize(int value) {
  for (var len = 1; len <= 8; len++) {
    if (value < (1 << (7 * len)) - 1) {
      final out = Uint8List(len);
      var v = value;
      for (var i = len - 1; i >= 0; i--) {
        out[i] = v & 0xFF;
        v >>= 8;
      }
      out[0] |= 0x80 >> (len - 1);
      return out;
    }
  }
  throw const FormatException('ukuran terlalu besar');
}

bool _idEq(Uint8List b, _El el, List<int> id) {
  if (el.idLen != id.length) return false;
  for (var i = 0; i < id.length; i++) {
    if (b[el.idStart + i] != id[i]) return false;
  }
  return true;
}

int _readUint(Uint8List b, int start, int len) {
  var v = 0;
  for (var i = 0; i < len; i++) {
    v = (v << 8) | b[start + i];
  }
  return v;
}
