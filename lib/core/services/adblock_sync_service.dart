import '../api/api_client.dart';

/// Server copy of the user's ad lists. Local SharedPreferences remain the
/// offline fallback and the source of truth while signed out.
///
/// Синхронизация требует входа на сайт: список хранится под аккаунтом
/// (`site_session`). Поэтому запросы идут через общий [ApiClient] — у него
/// есть cookie-jar с сессией. Отдельный Dio без cookie получал 401, и списки
/// молча не синхронизировались.
class AdBlockSyncService {
  static final AdBlockSyncService instance = AdBlockSyncService._internal();
  AdBlockSyncService._internal();

  /// Путь относительно ApiClient: его baseUrl уже содержит `/api`.
  static const _path = '/public/account/adblock';

  final _client = ApiClient();

  Future<Map<String, dynamic>?> fetch() async {
    try {
      final res = await _client.dio.get(_path);
      final data = res.data;
      if (data is Map<String, dynamic> && data['ok'] == true) return data;
    } catch (_) {}
    return null;
  }

  Future<bool> push({required bool enabled, required String custom, required String imported}) async {
    try {
      final res = await _client.dio.post(_path, data: {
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
