import 'dart:io';

import 'package:eclipse_vpn_windows/core/app_version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('appVersion совпадает с pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*(\d+\.\d+\.\d+)', multiLine: true).firstMatch(pubspec);
    expect(m, isNotNull);
    expect(appVersion, m!.group(1));
  });
}
