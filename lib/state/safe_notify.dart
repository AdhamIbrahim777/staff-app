import 'package:flutter/foundation.dart';

/// A controller can finish a network call after it was disposed (for example the person signed
/// out meanwhile). Notifying then throws in debug builds, so late notifications are dropped.
mixin SafeNotify on ChangeNotifier {
  bool _dead = false;

  @override
  void notifyListeners() {
    if (!_dead) super.notifyListeners();
  }

  @override
  void dispose() {
    _dead = true;
    super.dispose();
  }
}
