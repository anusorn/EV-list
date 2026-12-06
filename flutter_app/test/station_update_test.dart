import 'dart:convert';
import 'dart:io';

import 'package:ev_th_map/station_cache_io.dart';
import 'package:ev_th_map/station_update.dart';
import 'package:flutter_test/flutter_test.dart';

String stationFile(int count, {String prefix = 'evat_pea_'}) {
  final rows = [
    for (var i = 0; i < count; i++)
      ['$prefix$i', 'สถานี', 'PEA VOLTA', 'ที่อยู่', 'กรุงเทพมหานคร', 13.0 + i / 1000, 100.5, 2, 'DC_CCS2x2', 'dc'],
  ];
  return jsonEncode(rows);
}

String manifestBody({
  String? sha,
  String version = '2026-10-28T16:30:00+07:00',
  int? count,
  int schema = stationSchemaVersion,
}) {
  return jsonEncode({
    'schema_version': schema,
    'version': version,
    'generated_at': version,
    'sha256': sha,
    'station_count': count,
    'source': 'https://evsemap.evat.or.th/',
  });
}

class MemoryStore implements StationCacheStore {
  String? body;
  StationCacheMeta meta = const StationCacheMeta();
  int stationWrites = 0;

  @override
  Future<StationCacheMeta> readMeta() async => meta;

  @override
  Future<String?> readStations() async => body;

  @override
  Future<void> writeMeta(StationCacheMeta value) async {
    meta = value;
  }

  @override
  Future<void> writeStations(String json, StationCacheMeta value) async {
    body = json;
    meta = value;
    stationWrites += 1;
  }
}

class ScriptedGet {
  ScriptedGet(this.steps);
  final List<StationHttpResponse? Function(Uri uri, Map<String, String>? headers)> steps;
  final List<Uri> uris = [];
  final List<Map<String, String>?> headerLog = [];
  var calls = 0;

  Future<StationHttpResponse> call(Uri uri, {Map<String, String>? headers}) async {
    uris.add(uri);
    headerLog.add(headers);
    final step = steps[calls++];
    final response = step(uri, headers);
    if (response == null) throw Exception('offline');
    return response;
  }
}

StationHttpResponse httpBody(int status, String body, {Map<String, String>? headers}) {
  return StationHttpResponse(statusCode: status, bodyBytes: utf8.encode(body), headers: headers ?? const {});
}

void main() {
  final t0 = DateTime.utc(2026, 12, 1, 3);

  group('stationCheckIsDue', () {
    test('a missing check is due', () {
      expect(stationCheckIsDue(lastSuccessfulCheck: null, now: t0, manual: false), isTrue);
    });

    test('seven days later is due', () {
      expect(
        stationCheckIsDue(lastSuccessfulCheck: t0, now: t0.add(stationCheckInterval), manual: false),
        isTrue,
      );
    });

    test('just under seven days is not due', () {
      expect(
        stationCheckIsDue(
          lastSuccessfulCheck: t0,
          now: t0.add(stationCheckInterval).subtract(const Duration(seconds: 1)),
          manual: false,
        ),
        isFalse,
      );
    });

    test('a manual check is always due', () {
      expect(stationCheckIsDue(lastSuccessfulCheck: t0, now: t0, manual: true), isTrue);
    });
  });

  group('chooseDownload', () {
    test('matching hash skips the file', () {
      expect(
        chooseDownload(
          manifestAvailable: true,
          remoteSha: 'abc',
          localSha: 'abc',
          remoteVersion: '2',
          localVersion: '1',
        ),
        DownloadChoice.skipUnchanged,
      );
    });

    test('a different hash downloads', () {
      expect(
        chooseDownload(manifestAvailable: true, remoteSha: 'new', localSha: 'old'),
        DownloadChoice.download,
      );
    });

    test('version is used when there is no hash', () {
      expect(
        chooseDownload(
          manifestAvailable: true,
          remoteVersion: '2026-12-01',
          localVersion: '2026-12-01',
        ),
        DownloadChoice.skipUnchanged,
      );
      expect(
        chooseDownload(
          manifestAvailable: true,
          remoteVersion: '2026-12-06',
          localVersion: '2026-12-01',
        ),
        DownloadChoice.download,
      );
    });

    test('no manifest, or nothing to compare, downloads the full file', () {
      expect(chooseDownload(manifestAvailable: false, remoteSha: 'abc', localSha: 'abc'), DownloadChoice.download);
      expect(chooseDownload(manifestAvailable: true), DownloadChoice.download);
      expect(
        chooseDownload(manifestAvailable: true, remoteSha: 'abc'),
        DownloadChoice.download,
      );
    });

    test('an unknown schema is not applied', () {
      expect(
        chooseDownload(manifestAvailable: true, schemaVersion: 2, remoteSha: 'new', localSha: 'old'),
        DownloadChoice.skipIncompatible,
      );
    });
  });

  group('validateStationPayload', () {
    test('accepts a compact station array', () {
      final result = validateStationPayload(stationFile(4), previousCount: 4);
      expect(result.ok, isTrue);
      expect(result.count, 4);
    });

    test('rejects a drop below 80 percent of the previous count', () {
      expect(validateStationPayload(stationFile(7), previousCount: 10).reason, 'drop');
      expect(validateStationPayload(stationFile(8), previousCount: 10).ok, isTrue);
    });

    test('rejects a file under the minimum when there is no previous count', () {
      expect(validateStationPayload(stationFile(3)).reason, 'minimum');
    });

    test('rejects a count that disagrees with the manifest', () {
      expect(validateStationPayload(stationFile(4), previousCount: 4, expectedCount: 5).reason, 'count');
    });

    test('rejects a schema this app does not read', () {
      expect(validateStationPayload(stationFile(4), previousCount: 4, schemaVersion: 2).reason, 'schema');
    });

    test('rejects malformed rows', () {
      expect(validateStationPayload('{"stations":[]}').reason, 'shape');
      expect(validateStationPayload('not json').reason, 'parse');
      expect(validateStationPayload(jsonEncode([
        ['', 'n', 'b', 'a', 'p', 1, 2, 1, '', 'dc'],
      ]), previousCount: 1).reason, 'id');
      final dup = jsonEncode([
        ['same', 'n', 'b', 'a', 'p', 1, 2, 1, '', 'dc'],
        ['same', 'n', 'b', 'a', 'p', 1, 2, 1, '', 'dc'],
      ]);
      expect(validateStationPayload(dup, previousCount: 2).reason, 'id');
      expect(validateStationPayload(jsonEncode([
        ['id', 'n', 'b', 'a', 'p', 1, 2, 1, '', 'solar'],
      ]), previousCount: 1).reason, 'type');
    });
  });

  group('StationUpdater', () {
    late MemoryStore store;
    late DateTime clock;

    setUp(() {
      store = MemoryStore();
      clock = t0;
    });

    StationUpdater updater(ScriptedGet http) {
      return StationUpdater(get: http.call, store: store, clock: () => clock);
    }

    test('does not touch the network when the last check is still fresh', () async {
      store.meta = StationCacheMeta(lastSuccessfulCheck: clock);
      final http = ScriptedGet([]);
      final result = await updater(http).check(currentBody: stationFile(4));
      expect(result.status, StationUpdateStatus.skippedNotDue);
      expect(result.notice, isNull);
      expect(http.calls, 0);
    });

    test('a manual check runs inside the week', () async {
      store.meta = StationCacheMeta(lastSuccessfulCheck: clock);
      final current = stationFile(4);
      final http = ScriptedGet([
        (_, __) => httpBody(200, manifestBody(sha: sha256OfString(current), count: 4)),
      ]);
      final result = await updater(http).check(currentBody: current, manual: true);
      expect(result.status, StationUpdateStatus.unchanged);
      expect(result.notice, stationCurrentMessage);
      expect(http.uris.single.path, endsWith('manifest.json'));
      expect(store.stationWrites, 0);
      expect(store.meta.lastSuccessfulCheck, clock);
    });

    test('matching hash does not download the station file', () async {
      final current = stationFile(4);
      final http = ScriptedGet([
        (_, __) => httpBody(200, manifestBody(sha: sha256OfString(current), count: 4)),
      ]);
      final result = await updater(http).check(currentBody: current);
      expect(result.status, StationUpdateStatus.unchanged);
      expect(result.notice, isNull);
      expect(http.calls, 1);
    });

    test('a changed hash downloads, validates, and replaces', () async {
      final current = stationFile(10);
      final next = stationFile(10, prefix: 'evat_ea_');
      final http = ScriptedGet([
        (_, __) => httpBody(200, manifestBody(sha: sha256OfString(next), count: 10, version: '2026-12-06T09:00:00+07:00')),
        (_, headers) {
          expect(headers?['If-None-Match'], isNull);
          return httpBody(200, next, headers: {'ETag': '"next"'});
        },
      ]);
      final result = await updater(http).check(currentBody: current);
      expect(result.status, StationUpdateStatus.updated);
      expect(result.stationsJson, next);
      expect(result.notice, stationUpdatedMessage);
      expect(store.body, next);
      expect(store.meta.etag, '"next"');
      expect(store.meta.sha256, sha256OfString(next));
      expect(store.meta.stationCount, 10);
    });

    test('manifest failure falls back to the full file', () async {
      final current = stationFile(10);
      final next = stationFile(9);
      final http = ScriptedGet([
        (_, __) => null,
        (_, __) => httpBody(200, next),
      ]);
      final result = await updater(http).check(currentBody: current);
      expect(result.status, StationUpdateStatus.updated);
      expect(store.body, next);
    });

    test('If-None-Match 304 counts as a successful check when the manifest is missing', () async {
      store.meta = const StationCacheMeta(etag: '"cached"');
      final http = ScriptedGet([
        (_, __) => httpBody(404, 'missing'),
        (_, headers) {
          expect(headers?['If-None-Match'], '"cached"');
          return httpBody(304, '');
        },
      ]);
      final result = await updater(http).check(currentBody: stationFile(4));
      expect(result.status, StationUpdateStatus.unchanged);
      expect(store.stationWrites, 0);
      expect(store.meta.lastSuccessfulCheck, clock);
    });

    test('a drastic drop is not applied and is not recorded as a success', () async {
      final current = stationFile(10);
      final next = stationFile(4);
      final http = ScriptedGet([
        (_, __) => httpBody(200, manifestBody(sha: sha256OfString(next), count: 4)),
        (_, __) => httpBody(200, next),
      ]);
      final result = await updater(http).check(currentBody: current);
      expect(result.status, StationUpdateStatus.failed);
      expect(result.notice, isNull);
      expect(store.body, isNull);
      expect(store.meta.lastSuccessfulCheck, isNull);
    });

    test('a hash that does not match the manifest is rejected', () async {
      final current = stationFile(10);
      final next = stationFile(10, prefix: 'evat_ea_');
      final http = ScriptedGet([
        (_, __) => httpBody(200, manifestBody(sha: 'f' * 64, count: 10)),
        (_, __) => httpBody(200, next),
      ]);
      final result = await updater(http).check(currentBody: current);
      expect(result.status, StationUpdateStatus.failed);
      expect(store.stationWrites, 0);
    });

    test('an unsupported schema does not download and waits a week', () async {
      final http = ScriptedGet([
        (_, __) => httpBody(200, manifestBody(sha: 'f' * 64, count: 10, schema: 9)),
      ]);
      final result = await updater(http).check(currentBody: stationFile(10));
      expect(result.status, StationUpdateStatus.unchanged);
      expect(http.calls, 1);
      expect(store.meta.lastSuccessfulCheck, clock);
    });

    test('a network failure on both requests stays quiet and retries next time', () async {
      final http = ScriptedGet([(_, __) => null, (_, __) => null]);
      final result = await updater(http).check(currentBody: stationFile(4), manual: true);
      expect(result.status, StationUpdateStatus.failed);
      expect(result.notice, isNull);
      expect(store.meta.lastSuccessfulCheck, isNull);
    });
  });

  test('the file cache replaces stations atomically and reloads them', () async {
    final directory = await Directory.systemTemp.createTemp('station_cache');
    addTearDown(() => directory.delete(recursive: true));
    final cache = FileStationCacheStore(directory);
    final body = stationFile(4);
    await cache.writeStations(
      body,
      StationCacheMeta(lastSuccessfulCheck: t0, sha256: sha256OfString(body), stationCount: 4, etag: '"e"'),
    );
    expect(await cache.readStations(), body);
    final meta = await cache.readMeta();
    expect(meta.sha256, sha256OfString(body));
    expect(meta.etag, '"e"');
    expect(meta.lastSuccessfulCheck, t0);
    expect(File('${directory.path}${Platform.pathSeparator}stations.json.tmp').existsSync(), isFalse);
  });
}
