import 'package:local_auth/local_auth.dart';

final _auth = LocalAuthentication();

/// True if the phone has Touch ID, Face ID or a fingerprint sensor, set up.
Future<bool> fingerprintAvailable() async {
  try {
    if (!await _auth.isDeviceSupported()) return false;
    final kinds = await _auth.getAvailableBiometrics();
    return kinds.isNotEmpty;
  } catch (_) {
    return false;
  }
}

/// Shows the fingerprint / Face ID prompt. Biometrics only, so the phone's own
/// screen passcode (which staff may know) cannot be used instead.
Future<bool> askFingerprint(String reason) async {
  try {
    return await _auth.authenticate(
      localizedReason: reason,
      biometricOnly: true,
    );
  } catch (_) {
    return false;
  }
}
