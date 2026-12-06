import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'station_update.dart';

/// Station cache in the application support directory (Android and Windows).
class FileStationCacheStore implements StationCacheStore {
  FileStationCacheStore(this.directory);

  final Directory directory;

  File get _stations => File('${directory.path}${Platform.pathSeparator}stations.json');
  File get _meta => File('${directory.path}${Platform.pathSeparator}meta.json');

  Future<void> _atomicWrite(File dest, List<int> bytes) async {
    final tmp = File('${dest.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    if (await dest.exists()) await dest.delete();
    await tmp.rename(dest.path);
  }

  @override
  Future<String?> readStations() async {
    if (!await _stations.exists()) return null;
    return _stations.readAsString();
  }

  @override
  Future<StationCacheMeta> readMeta() async {
    if (!await _meta.exists()) return const StationCacheMeta();
    try {
      return stationMetaFromJson(jsonDecode(await _meta.readAsString()));
    } catch (_) {
      return const StationCacheMeta();
    }
  }

  @override
  Future<void> writeMeta(StationCacheMeta meta) async {
    await _atomicWrite(_meta, utf8.encode(jsonEncode(stationMetaToJson(meta))));
  }

  @override
  Future<void> writeStations(String jsonBody, StationCacheMeta meta) async {
    await _atomicWrite(_stations, utf8.encode(jsonBody));
    await writeMeta(meta);
  }
}

Future<StationCacheStore> openStationCacheStore() async {
  final root = await getApplicationSupportDirectory();
  final directory = Directory('${root.path}${Platform.pathSeparator}station_data');
  await directory.create(recursive: true);
  return FileStationCacheStore(directory);
}
