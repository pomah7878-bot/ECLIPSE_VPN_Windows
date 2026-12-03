import 'dart:convert';

import 'package:dio/dio.dart';

import '../api/api_client.dart';

/// Server copy of the user's ad lists. Local SharedPreferences remain the
/// offline fallback and the source of truth while signed out.
class AdBlockSyncService {
  static final AdBlockSyncService instance = AdBlockSyncService._internal();
  AdBlockSyncService._internal();

  static const _path = '/api/public/account/adblock';

  final Dio _dio = Dio(BaseOptions(
    baseUrl: ApiClient.apiBaseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 15),
    headers: {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'X-Eclipse-App': '1',
      'X-Eclipse-Platform': 'windows',
    },
  ));

  Future<Map<String, dynamic>?> fetch() async {
    try {
      final res = await _dio.get(_path);
      final data = res.data;
      if (data is Map<String, dynamic> && data['ok'] == true) return data;
    } catch (_) {}
    return null;
  }

  Future<bool> push({required bool enabled, required String custom, required String imported}) async {
    try {
      final res = await _dio.post(_path, data: {
        'enabled': enabled,
        'custom': custom,
        'imported': imported,
      });
      final data = res.data;
      return data is Map<String, dynamic> && data['ok'] == true;
    } catch (_) {}
    return false;
  }
}
