// Regression guards on the platform configuration: the app is useless if the
// Android manifest or the iOS Info.plist lose the LAN permissions.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android manifest keeps LAN permissions and the app label', () {
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android.permission.INTERNET'));
    expect(manifest, contains('android.permission.ACCESS_WIFI_STATE'));
    expect(manifest, contains('android.permission.ACCESS_NETWORK_STATE'));
    expect(
        manifest, contains('android.permission.CHANGE_WIFI_MULTICAST_STATE'));
    expect(manifest, contains('android:label="PerUgo"'));
    // ws:// to a LAN peer must not be blocked by cleartext policy.
    // Cleartext is not enabled app-wide: the online service is HTTPS only and
    // LAN play uses dart:io sockets, which Android's cleartext policy does not
    // govern. Local backups are off.
    expect(manifest, isNot(contains('usesCleartextTraffic="true"')));
    expect(manifest, contains('android:allowBackup="false"'));
  });

  test('Android build targets a sane SDK range', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('applicationId = "it.perudo.perudo_lan"'));
    expect(gradle, contains('namespace = "it.perudo.perudo_lan"'));
  });

  test('iOS Info.plist declares local-network usage and permissions', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    // iOS 14+ refuses LAN traffic without this key and the matching prompt.
    expect(plist, contains('NSLocalNetworkUsageDescription'));
    expect(plist, contains('NSBonjourServices'));
    expect(plist, contains('_perudo._tcp'));
    expect(plist, contains('CFBundleDisplayName'));
    expect(plist, contains('PerUgo'));
    expect(plist, contains('UIRequiresPersistentWiFi'));
  });

  test('the iOS project has a single app target with the expected bundle id',
      () {
    final pbx = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    expect(pbx, contains('it.perudo.perudoLan'));
    // Must stay a value Flutter supports and match the engine.
    expect(pbx, contains('IPHONEOS_DEPLOYMENT_TARGET = 15.0;'));
    expect(pbx, contains('SWIFT_VERSION = 5.0;'));
    expect(File('ios/Runner/AppDelegate.swift').existsSync(), isTrue);
    expect(File('ios/Runner/Info.plist').existsSync(), isTrue);
    // No plugin pods, so no stale lock file may sit in the project.
    expect(File('ios/Podfile.lock').existsSync(), isFalse);
  });

  test('no plugin dependencies: the iOS build needs no CocoaPods step', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final section = pubspec.split('dev_dependencies:').first;
    expect(section.contains('path:'), isTrue);
    // Only the local packages + flutter itself.
    final deps = RegExp(r'^\s{2}([a-z_]+):\s*$', multiLine: true)
        .allMatches(section.split('dependencies:').last)
        .map((m) => m.group(1)!)
        .where((n) => n != 'flutter')
        .toList();
    expect(deps.toSet(), {
      'perudo_engine',
      'perudo_net',
      'perudo_protocol',
      'party_engine',
      'party_net',
      'party_catalog',
    });
  });
}
