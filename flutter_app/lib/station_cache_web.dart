import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'station_update.dart';

const _bodyKey = 'station_cache_v1';
const _metaKey = 'station_cache_meta_v1';

/// Web has no app-support directory. Keep the cache in local storage when it
/// fits; if the write is refused, the caller keeps the bundled stations.
class PrefsStationCacheStore implements StationCacheStore {
  PrefsStationCacheStore(this.prefs);

  final SharedPreferences prefs;

  @override
  Future<String?> readStations() async => prefs.getString(_bodyKey);

  @override
  Future<StationCacheMeta> readMeta() async {
    final raw = prefs.getString(_metaKey);
    if (raw == null || raw.isEmpty) return const StationCacheMeta();
    try {
      return stationMetaFromJson(jsonDecode(raw));
    } catch (_) {
      return const StationCacheMeta();
    }
  }

  @override
  Future<void> writeMeta(StationCacheMeta meta) async {
    final saved = await prefs.setString(_metaKey, jsonEncode(stationMetaToJson(meta)));
    if (!saved) throw StateError('station check time was not saved');
  }

  @override
  Future<void> writeStations(String jsonBody, StationCacheMeta meta) async {
    final saved = await prefs.setString(_bodyKey, jsonBody);
    if (!saved) throw StateError('station cache was not saved');
    await writeMeta(meta);
  }
}

Future<StationCacheStore> openStationCacheStore() async {
  final prefs = await SharedPreferences.getInstance();
  return PrefsStationCacheStore(prefs);
}
