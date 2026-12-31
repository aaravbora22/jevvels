import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/features/app_lock/app_lock.dart';
import 'package:jevvels/core/ui/ui.dart';

void main() {
  late DateTime now;
  late String? saved;
  late Future<bool> Function() faceId;
  late int asked;

  setUp(() {
    now = DateTime(2026, 12, 29, 12);
    saved = 'true';
    faceId = () async => true;
    asked = 0;
  });

  Future<AppLock> newLock() async {
    final lock = AppLock(
      readSetting: () async => saved,
      writeSetting: (value) async => saved = value,
      authenticate: (_) {
        asked++;
        return faceId();
      },
      now: () => now,
    );
    await lock.load();
    return lock;
  }

  void leave(AppLock lock, {bool loggedIn = true}) {
    lock.onLifecycle(AppLifecycleState.inactive, loggedIn: loggedIn);
    lock.onLifecycle(AppLifecycleState.hidden, loggedIn: loggedIn);
    lock.onLifecycle(AppLifecycleState.paused, loggedIn: loggedIn);
  }

  Future<void> comeBack(AppLock lock, {bool loggedIn = true}) async {
    lock.onLifecycle(AppLifecycleState.hidden, loggedIn: loggedIn);
    lock.onLifecycle(AppLifecycleState.inactive, loggedIn: loggedIn);
    lock.onLifecycle(AppLifecycleState.resumed, loggedIn: loggedIn);
    await pumpEventQueue();
  }

  test('asks after a while away, not after a moment', () async {
    final lock = await newLock();
    leave(lock);
    expect(lock.value, AppLockState.covered);
    now = now.add(const Duration(seconds: 20));
    await comeBack(lock);
    expect([lock.value, asked], [AppLockState.open, 0]);

    faceId = () async => false;
    leave(lock);
    now = now.add(const Duration(seconds: 31));
    await comeBack(lock);
    expect([lock.value, lock.failed, asked], [AppLockState.locked, true, 1]);

    faceId = () async => true;
    await lock.unlock();
    expect([lock.value, lock.failed], [AppLockState.open, false]);
  });

  test('setting the clock back does not avoid it', () async {
    final lock = await newLock();
    leave(lock);
    now = now.subtract(const Duration(hours: 1));
    await comeBack(lock);
    expect(asked, 1);
  });

  test('leaving again while locked does not open it', () async {
    final lock = await newLock();
    faceId = () async => throw Exception('locked out');
    lock.lock();
    await lock.unlock();
    leave(lock);
    await comeBack(lock); // within the 30 seconds
    expect([lock.value, asked], [AppLockState.locked, 2]);
  });

  test('does nothing when off or logged out', () async {
    saved = null;
    final off = await newLock();
    leave(off);
    expect(off.value, AppLockState.open);
    now = now.add(const Duration(hours: 1));
    await comeBack(off);
    off.lock();
    expect([off.value, asked], [AppLockState.open, 0]);

    saved = 'true';
    final loggedOut = await newLock();
    leave(loggedOut, loggedIn: false);
    now = now.add(const Duration(hours: 1));
    await comeBack(loggedOut, loggedIn: false);
    expect([loggedOut.value, asked], [AppLockState.open, 0]);
  });

  test('turning it on needs Face ID, turning it off does not', () async {
    saved = null;
    final lock = await newLock();
    faceId = () async => false;
    expect(await lock.setEnabled(true), isFalse);
    expect([lock.enabled, saved], [false, null]);
    faceId = () async => true;
    expect(await lock.setEnabled(true), isTrue);
    expect([lock.enabled, saved], [true, 'true']);
    await lock.setEnabled(false);
    expect([lock.enabled, saved, asked], [false, 'false', 2]);
  });

  test('locks if the setting cannot be read', () async {
    final lock = AppLock(
      readSetting: () async => throw Exception('keychain'),
      writeSetting: (_) async {},
      authenticate: (_) async => false,
    );
    await lock.load();
    lock.lock();
    expect(lock.value, AppLockState.locked);
  });

  testWidgets('hides the page and keeps what was typed', (tester) async {
    final lock = await newLock();
    var password = 0;
    await tester.pumpWidget(MaterialApp(
      theme: jevTheme(Brightness.dark),
      builder: (_, child) => AppLockGate(
        lock: lock,
        isLoggedIn: () => true,
        onUsePassword: () => password++,
        child: child!,
      ),
      home: const Scaffold(body: TextField()),
    ));
    await tester.enterText(find.byType(TextField), 'half filled');

    faceId = () async => false;
    lock.lock();
    await lock.unlock();
    await tester.pumpAndSettle();
    expect(find.textContaining("Face ID didn't work"), findsOneWidget);
    expect(find.byType(TextField).hitTestable(), findsNothing);

    faceId = () async => true;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Unlock'), findsNothing);
    expect(find.text('half filled'), findsOneWidget);
    expect(find.byType(TextField).hitTestable(), findsOneWidget);

    lock.lock();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use password'));
    await tester.pumpAndSettle();
    expect([password, lock.value], [1, AppLockState.open]);
  });
}
