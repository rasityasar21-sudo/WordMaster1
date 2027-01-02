import 'dart:convert';

import 'package:flutter/services.dart';

/// Reads a bundled UTF-8 text asset and decodes it on the calling isolate.
///
/// [AssetBundle.loadString] moves decoding of assets of 50 KB or more to a
/// background isolate, whose reply never arrives inside the fake-async zone
/// of `testWidgets`. The bundled content packs are small enough to decode
/// directly.
Future<String> loadAssetText(String path, {AssetBundle? bundle}) async {
  final data = await (bundle ?? rootBundle).load(path);
  return utf8.decode(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
}
