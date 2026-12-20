import 'dart:convert';
import 'dart:io';
import 'dart:math';

// A phone-to-phone copy sent as a series of QR codes. The data is gzipped,
// turned into text and cut into pieces. Each QR code carries one piece:
//   SB1|<session>|<piece number>|<number of pieces>|<text>
// The receiving phone collects pieces in any order until it has them all.

const _prefix = 'SB1';
const _pieceSize = 400;

List<String> encodeTransfer(String json) {
  final packed = base64Encode(gzip.encode(utf8.encode(json)));
  final session = Random().nextInt(0xFFFFFF).toRadixString(16).padLeft(6, '0');
  final total = (packed.length / _pieceSize).ceil();
  return [
    for (var i = 0; i < total; i++)
      '$_prefix|$session|$i|$total|'
          '${packed.substring(i * _pieceSize, min(packed.length, (i + 1) * _pieceSize))}',
  ];
}

class TransferReceiver {
  String? _session;
  int _total = 0;
  final _pieces = <int, String>{};

  int get received => _pieces.length;
  int get total => _total;
  bool get done => _total > 0 && _pieces.length == _total;

  /// Returns false if [code] is not a Shop Book transfer code.
  bool add(String code) {
    final p = code.split('|');
    if (p.length != 5 || p[0] != _prefix) return false;
    final index = int.tryParse(p[2]);
    final total = int.tryParse(p[3]);
    if (index == null || total == null || total < 1) return false;
    if (index < 0 || index >= total) return false;
    if (_session != p[1] || _total != total) {
      // A new transfer started, so forget pieces of the old one.
      _session = p[1];
      _total = total;
      _pieces.clear();
    }
    _pieces[index] = p[4];
    return true;
  }

  /// The original JSON once every piece has arrived. Throws if the data is
  /// damaged (gzip checks its own checksum).
  String get json {
    final packed = [for (var i = 0; i < _total; i++) _pieces[i]!].join();
    return utf8.decode(gzip.decode(base64Decode(packed)));
  }
}
