// Weekly station-data refresh. Pure Dart: no files, no widgets.
// The charger list is published from main at published/stations.json with published/manifest.json.
import 'dart:convert';

import 'package:crypto/crypto.dart';

const stationSchemaVersion = 1;
const stationCheckInterval = Duration(days: 7);
const stationMinimumCount = 1000;
const stationMinimumFraction = 0.8;

const stationManifestUrl =
    'https://raw.githubusercontent.com/anusorn/EV-list/main/published/manifest.json';
const stationDataUrl =
    'https://raw.githubusercontent.com/anusorn/EV-list/main/published/stations.json';

const stationUpdatedMessage = 'อัปเดตข้อมูลสถานีแล้ว';
const stationCurrentMessage = 'ข้อมูลสถานีเป็นเวอร์ชันล่าสุดแล้ว';

const stationTypes = {'ac', 'dc', 'both', 'unknown'};

String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

String sha256OfString(String body) => sha256Hex(utf8.encode(body));

class StationManifest {
  final int? schemaVersion;
  final String? version;
  final String? generatedAt;
  final String? sha256;
  final int? stationCount;

  const StationManifest({
    this.schemaVersion,
    this.version,
    this.generatedAt,
    this.sha256,
    this.stationCount,
  });
}

class StationValidation {
  final bool ok;
  final String? reason;
  final int count;

  const StationValidation.ok(this.count) : ok = true, reason = null;
  const StationValidation.fail(this.reason) : ok = false, count = 0;
}

class StationCacheMeta {
  final DateTime? lastSuccessfulCheck;
  final String? sha256;
  final String? version;
  final String? etag;
  final int? stationCount;

  const StationCacheMeta({
    this.lastSuccessfulCheck,
    this.sha256,
    this.version,
    this.etag,
    this.stationCount,
  });
}

Map<String, dynamic> stationMetaToJson(StationCacheMeta meta) => {
      'last_successful_check': meta.lastSuccessfulCheck?.toUtc().toIso8601String(),
      'sha256': meta.sha256,
      'version': meta.version,
      'etag': meta.etag,
      'station_count': meta.stationCount,
    };

StationCacheMeta stationMetaFromJson(Object? raw) {
  if (raw is! Map) return const StationCacheMeta();
  DateTime? checked;
  final stamp = raw['last_successful_check'];
  if (stamp is String && stamp.isNotEmpty) checked = DateTime.tryParse(stamp);
  final count = raw['station_count'];
  return StationCacheMeta(
    lastSuccessfulCheck: checked,
    sha256: raw['sha256'] is String ? raw['sha256'] as String : null,
    version: raw['version'] is String ? raw['version'] as String : null,
    etag: raw['etag'] is String ? raw['etag'] as String : null,
    stationCount: count is num ? count.toInt() : null,
  );
}

abstract class StationCacheStore {
  Future<String?> readStations();
  Future<StationCacheMeta> readMeta();
  Future<void> writeMeta(StationCacheMeta meta);
  Future<void> writeStations(String json, StationCacheMeta meta);
}

class StationHttpResponse {
  final int statusCode;
  final List<int> bodyBytes;
  final Map<String, String> headers;

  const StationHttpResponse({
    required this.statusCode,
    required this.bodyBytes,
    this.headers = const {},
  });

  String get body => utf8.decode(bodyBytes);

  String? header(String name) {
    final want = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == want && entry.value.isNotEmpty) return entry.value;
    }
    return null;
  }
}

typedef StationHttpGet = Future<StationHttpResponse> Function(
  Uri uri, {
  Map<String, String>? headers,
});

enum StationUpdateStatus { skippedNotDue, unchanged, updated, failed }

class StationUpdateResult {
  final StationUpdateStatus status;
  final String? stationsJson;
  final bool manual;

  const StationUpdateResult(this.status, {this.stationsJson, this.manual = false});

  /// Thai snackbar text. Failures stay quiet; a manual check that finds
  /// nothing new still tells the person the data is current.
  String? get notice {
    if (status == StationUpdateStatus.updated) return stationUpdatedMessage;
    if (status == StationUpdateStatus.unchanged && manual) return stationCurrentMessage;
    return null;
  }
}

enum DownloadChoice { skipUnchanged, skipIncompatible, download }

bool stationCheckIsDue({
  required DateTime? lastSuccessfulCheck,
  required DateTime now,
  required bool manual,
  Duration interval = stationCheckInterval,
}) {
  if (manual) return true;
  if (lastSuccessfulCheck == null) return true;
  return !now.isBefore(lastSuccessfulCheck.add(interval));
}

/// Manifest missing, or no hash and no version to compare, means download
/// the whole station file. A schema this app cannot read is left alone.
DownloadChoice chooseDownload({
  required bool manifestAvailable,
  int? schemaVersion,
  String? remoteSha,
  String? remoteVersion,
  String? localSha,
  String? localVersion,
  int supportedSchema = stationSchemaVersion,
}) {
  if (!manifestAvailable) return DownloadChoice.download;
  if (schemaVersion != null && schemaVersion != supportedSchema) {
    return DownloadChoice.skipIncompatible;
  }
  final remoteHash = _blankToNull(remoteSha);
  final localHash = _blankToNull(localSha);
  if (remoteHash != null && localHash != null) {
    return remoteHash == localHash ? DownloadChoice.skipUnchanged : DownloadChoice.download;
  }
  final remoteVer = _blankToNull(remoteVersion);
  final localVer = _blankToNull(localVersion);
  if (remoteVer != null && localVer != null) {
    return remoteVer == localVer ? DownloadChoice.skipUnchanged : DownloadChoice.download;
  }
  return DownloadChoice.download;
}

String? _blankToNull(String? value) =>
    (value == null || value.trim().isEmpty) ? null : value.trim();

StationManifest? tryParseManifest(String body) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is! Map) return null;
    final schema = decoded['schema_version'];
    final count = decoded['station_count'];
    return StationManifest(
      schemaVersion: schema is num ? schema.toInt() : null,
      version: decoded['version']?.toString(),
      generatedAt: decoded['generated_at']?.toString(),
      sha256: decoded['sha256'] is String ? decoded['sha256'] as String : null,
      stationCount: count is num ? count.toInt() : null,
    );
  } catch (_) {
    return null;
  }
}

int? stationCountOf(String body) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is List) return decoded.length;
  } catch (_) {}
  return null;
}

/// Parses the compact station array and rejects a file that should not replace
/// the one already in use. [previousCount] turns on the "not under 80%" rule.
/// With no previous count, a file smaller than [stationMinimumCount] is rejected.
StationValidation validateStationPayload(
  String body, {
  int? previousCount,
  int? expectedCount,
  int? schemaVersion,
  int minimumCount = stationMinimumCount,
  double minimumFraction = stationMinimumFraction,
}) {
  if (schemaVersion != null && schemaVersion != stationSchemaVersion) {
    return const StationValidation.fail('schema');
  }
  final dynamic decoded;
  try {
    decoded = jsonDecode(body);
  } catch (_) {
    return const StationValidation.fail('parse');
  }
  if (decoded is! List) return const StationValidation.fail('shape');
  final ids = <String>{};
  for (final row in decoded) {
    if (row is! List || row.length < 10) return const StationValidation.fail('shape');
    final id = row[0];
    if (id is! String || id.isEmpty || !ids.add(id)) {
      return const StationValidation.fail('id');
    }
    if (!_isText(row[1]) || !_isText(row[2]) || !_isText(row[3]) || !_isText(row[4]) || !_isText(row[8])) {
      return const StationValidation.fail('text');
    }
    if (row[5] is! num || row[6] is! num) return const StationValidation.fail('coordinates');
    final lat = (row[5] as num).toDouble();
    final lng = (row[6] as num).toDouble();
    if (!lat.isFinite || !lng.isFinite) return const StationValidation.fail('coordinates');
    final heads = row[7];
    if (heads != null && heads is! int) return const StationValidation.fail('heads');
    if (!stationTypes.contains(row[9])) return const StationValidation.fail('type');
  }
  final count = decoded.length;
  if (expectedCount != null && expectedCount != count) {
    return const StationValidation.fail('count');
  }
  if (previousCount != null) {
    if (count < previousCount * minimumFraction) {
      return const StationValidation.fail('drop');
    }
  } else if (count < minimumCount) {
    return const StationValidation.fail('minimum');
  }
  return StationValidation.ok(count);
}

bool _isText(dynamic value) => value == null || value is String;

class StationUpdater {
  final StationHttpGet get;
  final StationCacheStore store;
  final DateTime Function() now;
  final Uri manifestUri;
  final Uri stationsUri;
  final Duration interval;
  final Map<String, String> headers;

  StationUpdater({
    required this.get,
    required this.store,
    DateTime Function()? clock,
    Uri? manifestUri,
    Uri? stationsUri,
    this.interval = stationCheckInterval,
    this.headers = const {},
  })  : now = clock ?? DateTime.now,
        manifestUri = manifestUri ?? Uri.parse(stationManifestUrl),
        stationsUri = stationsUri ?? Uri.parse(stationDataUrl);

  Future<StationUpdateResult> check({required String currentBody, bool manual = false}) async {
    final meta = await store.readMeta();
    final clock = now();
    if (!stationCheckIsDue(
      lastSuccessfulCheck: meta.lastSuccessfulCheck,
      now: clock,
      manual: manual,
      interval: interval,
    )) {
      return StationUpdateResult(StationUpdateStatus.skippedNotDue, manual: manual);
    }

    StationManifest? manifest;
    var manifestAvailable = false;
    try {
      final response = await get(manifestUri, headers: headers);
      if (response.statusCode == 200) {
        manifest = tryParseManifest(response.body);
        manifestAvailable = manifest != null;
      }
    } catch (_) {
      manifestAvailable = false;
    }

    final localSha = sha256OfString(currentBody);
    final choice = chooseDownload(
      manifestAvailable: manifestAvailable,
      schemaVersion: manifest?.schemaVersion,
      remoteSha: manifest?.sha256,
      remoteVersion: manifest?.version,
      localSha: localSha,
      localVersion: meta.version,
    );
    if (choice != DownloadChoice.download) {
      await store.writeMeta(StationCacheMeta(
        lastSuccessfulCheck: clock,
        sha256: localSha,
        version: manifest?.version ?? meta.version,
        etag: meta.etag,
        stationCount: stationCountOf(currentBody) ?? meta.stationCount,
      ));
      return StationUpdateResult(StationUpdateStatus.unchanged, manual: manual);
    }

    final requestHeaders = Map<String, String>.from(headers);
    // If-None-Match is only a shortcut when the manifest itself could not be
    // read. A manifest that names a different hash or version needs the body.
    if (!manifestAvailable && meta.etag != null && meta.etag!.isNotEmpty) {
      requestHeaders['If-None-Match'] = meta.etag!;
    }

    final StationHttpResponse response;
    try {
      response = await get(stationsUri, headers: requestHeaders);
    } catch (_) {
      return StationUpdateResult(StationUpdateStatus.failed, manual: manual);
    }
    if (response.statusCode == 304) {
      await store.writeMeta(StationCacheMeta(
        lastSuccessfulCheck: clock,
        sha256: localSha,
        version: meta.version,
        etag: response.header('etag') ?? meta.etag,
        stationCount: stationCountOf(currentBody) ?? meta.stationCount,
      ));
      return StationUpdateResult(StationUpdateStatus.unchanged, manual: manual);
    }
    if (response.statusCode != 200) {
      return StationUpdateResult(StationUpdateStatus.failed, manual: manual);
    }

    final downloadedSha = sha256Hex(response.bodyBytes);
    if (_blankToNull(manifest?.sha256) != null && downloadedSha != manifest!.sha256) {
      return StationUpdateResult(StationUpdateStatus.failed, manual: manual);
    }
    final validation = validateStationPayload(
      response.body,
      previousCount: stationCountOf(currentBody),
      expectedCount: manifest?.stationCount,
      schemaVersion: manifest?.schemaVersion,
    );
    if (!validation.ok) {
      return StationUpdateResult(StationUpdateStatus.failed, manual: manual);
    }
    await store.writeStations(
      response.body,
      StationCacheMeta(
        lastSuccessfulCheck: clock,
        sha256: downloadedSha,
        version: manifest?.version ?? meta.version,
        etag: response.header('etag') ?? meta.etag,
        stationCount: validation.count,
      ),
    );
    return StationUpdateResult(
      StationUpdateStatus.updated,
      stationsJson: response.body,
      manual: manual,
    );
  }
}
