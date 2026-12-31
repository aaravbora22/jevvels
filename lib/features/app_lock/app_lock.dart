import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import 'package:jevvels/core/ui/ui.dart';

enum AppLockState {
  open,

  /// Hidden while the app isn't in front, such as in the app switcher.
  covered,

  /// Hidden until Face ID or the password.
  locked,
}

/// Asks for Face ID on opening the app and on coming back to it, if the user
/// turned that on in Settings.
class AppLock extends ValueNotifier<AppLockState> {
  static final instance = AppLock(
    readSetting: () => _storage.read(key: _key),
    writeSetting: (value) => _storage.write(key: _key, value: value),
    authenticate: (reason) => LocalAuthentication().authenticate(
      localizedReason: reason,
      options: const AuthenticationOptions(biometricOnly: true),
    ),
  );

  static const _storage = FlutterSecureStorage();
  static const _key = 'biometric_enabled';

  /// Time away that doesn't ask again, such as to copy a price.
  static const grace = Duration(seconds: 30);

  final Future<String?> Function() _readSetting;
  final Future<void> Function(String) _writeSetting;
  final Future<bool> Function(String reason) _authenticate;
  final DateTime Function() _now;

  AppLock({
    required Future<String?> Function() readSetting,
    required Future<void> Function(String) writeSetting,
    required Future<bool> Function(String reason) authenticate,
    DateTime Function() now = DateTime.now,
  })  : _readSetting = readSetting,
        _writeSetting = writeSetting,
        _authenticate = authenticate,
        _now = now,
        super(AppLockState.open);

  bool _enabled = false;
  bool get enabled => _enabled;

  bool _asking = false;
  DateTime? _leftAt;

  /// Whether Face ID was tried since locking and didn't work.
  bool failed = false;

  Future<void> load() async {
    try {
      _enabled = await _readSetting() == 'true';
    } catch (e) {
      // Not knowing must not leave the portfolio open
      debugPrint('Could not read the Face ID setting: $e');
      _enabled = true;
    }
  }

  /// Turning it on asks for Face ID first. Returns whether that worked.
  Future<bool> setEnabled(bool on) async {
    if (on && !await _authenticate('Turn on Face ID for Jevvels')) return false;
    await _writeSetting('$on');
    _enabled = on;
    return true;
  }

  void lock() {
    if (!_enabled || value == AppLockState.locked) return;
    failed = false;
    value = AppLockState.locked;
  }

  /// Asks for Face ID, if locked.
  Future<void> unlock() async {
    if (_asking || value != AppLockState.locked) return;
    _asking = true;
    var ok = false;
    try {
      ok = await _authenticate('Unlock Jevvels');
    } catch (e) {
      debugPrint('Face ID failed: $e'); // stays locked
    }
    _asking = false;
    if (ok) {
      release();
    } else {
      failed = true;
      notifyListeners();
    }
  }

  /// Opens without Face ID: the user is on the way to the login page.
  void release() {
    failed = false;
    _leftAt = null;
    value = AppLockState.open;
  }

  void onLifecycle(AppLifecycleState state, {required bool loggedIn}) {
    switch (state) {
      case AppLifecycleState.inactive:
        // The Face ID prompt also causes this, but then it is locked already
        if (_enabled && loggedIn && value == AppLockState.open) {
          value = AppLockState.covered;
        }
      case AppLifecycleState.paused:
        _leftAt ??= _now();
      case AppLifecycleState.resumed:
        final leftAt = _leftAt;
        _leftAt = null;
        final away = leftAt == null ? Duration.zero : _now().difference(leftAt);
        // Negative if the clock was set back meanwhile
        if (loggedIn && (away > grace || away.isNegative)) lock();
        if (value == AppLockState.covered) value = AppLockState.open;
        if (value == AppLockState.locked && leftAt != null) unlock();
      case AppLifecycleState.hidden || AppLifecycleState.detached:
        break;
    }
  }
}

/// Covers the whole app, dialogs included, while [lock] isn't open.
class AppLockGate extends StatefulWidget {
  final AppLock lock;
  final bool Function() isLoggedIn;
  final VoidCallback onUsePassword;
  final Widget child;

  const AppLockGate({
    super.key,
    required this.lock,
    required this.isLoggedIn,
    required this.onUsePassword,
    required this.child,
  });

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      widget.lock.onLifecycle(state, loggedIn: widget.isLoggedIn());

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.lock,
      builder: (context, _) {
        final hidden = widget.lock.value != AppLockState.open;
        final locked = widget.lock.value == AppLockState.locked;
        return Stack(
          children: [
            // Kept, so a half-filled form is still there after unlocking
            ExcludeFocus(
              excluding: locked,
              child: ExcludeSemantics(excluding: hidden, child: widget.child),
            ),
            if (hidden) Positioned.fill(child: _screen(context, locked)),
          ],
        );
      },
    );
  }

  Widget _screen(BuildContext context, bool locked) {
    final gold = context.jevColors.accentText;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.diamond, size: 90, color: gold),
              const SizedBox(height: 20),
              Text('Jevvels',
                  style: context.jevText.display.copyWith(color: gold)),
              if (locked) ...[
                const SizedBox(height: 32),
                if (widget.lock.failed) ...[
                  Text(
                    "Face ID didn't work. Try again, or log in with your "
                    'password.',
                    textAlign: TextAlign.center,
                    style: context.jevText.body,
                  ),
                  const SizedBox(height: 24),
                ],
                JevButton(label: 'Unlock', onPressed: widget.lock.unlock),
                const SizedBox(height: 12),
                JevButton(
                  label: 'Use password',
                  kind: JevButtonKind.outlined,
                  onPressed: () {
                    widget.lock.release();
                    widget.onUsePassword();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
