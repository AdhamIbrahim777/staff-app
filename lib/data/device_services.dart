import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';

import '../core/config.dart';

class GeoFix {
  const GeoFix(this.lat, this.lng, this.accuracy);
  final double lat;
  final double lng;
  final int accuracy;
}

class LocationService {
  /// Current high-accuracy position, or null when location is off/denied/slow.
  /// The server marks such a punch for review, for review.
  Future<GeoFix?> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied)
        p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied ||
          p == LocationPermission.deniedForever)
        return null;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return GeoFix(pos.latitude, pos.longitude, pos.accuracy.round());
    } catch (_) {
      return null;
    }
  }
}

class PickedPhoto {
  const PickedPhoto({
    required this.dataUrl,
    required this.thumb,
    required this.bytes,
  });
  final String dataUrl; // data:image/jpeg;base64,...
  final String
  thumb; // tiny preview for the office list ('' when it would be too big)
  final Uint8List bytes; // for the on-screen preview
}

class PhotoTooLarge implements Exception {
  @override
  String toString() => 'The photo is too large. Take a smaller one.';
}

class PhotoService {
  final _picker = ImagePicker();

  /// Camera or gallery -> JPEG data URL small enough for the main system.
  /// Returns null when the person cancels.
  Future<PickedPhoto?> pick(ImageSource source) async {
    final f = await _picker.pickImage(
      source: source,
      maxWidth: 1400,
      maxHeight: 1400,
      imageQuality: 80,
    );
    if (f == null) return null;
    final raw = await f.readAsBytes();
    final out = await compute(_shrink, raw);
    if (out == null) throw PhotoTooLarge();
    return PickedPhoto(dataUrl: out.$1, thumb: out.$2, bytes: out.$3);
  }
}

/// Runs in an isolate. Tries 1400px/72, 1000px/60, 800px/50.
(String, String, Uint8List)? _shrink(Uint8List raw) {
  final src = img.decodeImage(raw);
  if (src == null) return null;
  final longest = src.width > src.height ? src.width : src.height;
  Uint8List? best;
  for (final (mx, q) in [(1400, 72), (1000, 60), (800, 50)]) {
    final k = longest > mx ? mx / longest : 1.0;
    final scaled = k < 1
        ? img.copyResize(
            src,
            width: (src.width * k).round(),
            height: (src.height * k).round(),
          )
        : src;
    final bytes = Uint8List.fromList(img.encodeJpg(scaled, quality: q));
    final url = 'data:image/jpeg;base64,${base64Encode(bytes)}';
    if (url.length <= AppConfig.maxPhotoChars) {
      best = bytes;
      break;
    }
  }
  if (best == null) return null;

  var thumb = '';
  final k = longest > 120 ? 120 / longest : 1.0;
  final small = k < 1
      ? img.copyResize(
          src,
          width: (src.width * k).round().clamp(1, 120),
          height: (src.height * k).round().clamp(1, 120),
        )
      : src;
  for (final q in [60, 45, 30]) {
    final u =
        'data:image/jpeg;base64,${base64Encode(img.encodeJpg(small, quality: q))}';
    if (u.length <= AppConfig.maxThumbChars) {
      thumb = u;
      break;
    }
  }
  return ('data:image/jpeg;base64,${base64Encode(best)}', thumb, best);
}

class BiometricService {
  final _auth = LocalAuthentication();

  /// Fingerprint, face or the phone's own PIN/pattern is set up.
  Future<bool> available() async {
    if (kIsWeb) return false; // local_auth has no web support
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticate(String reason) async {
    if (kIsWeb) return false;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(stickyAuth: true),
      );
    } catch (_) {
      return false;
    }
  }
}
