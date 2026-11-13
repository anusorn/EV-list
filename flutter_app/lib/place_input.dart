// Parses origin/destination text: place names, lat/lng pairs, or Google Maps links.
// Pure Dart — no I/O. Short-link redirects and Nominatim lookups live in the app.

class ParsedCoords {
  final double lat;
  final double lng;
  const ParsedCoords(this.lat, this.lng);

  bool almostEquals(ParsedCoords other, [double eps = 1e-9]) =>
      (lat - other.lat).abs() < eps && (lng - other.lng).abs() < eps;
}

enum PlaceInputKind { name, coordinates, mapsLink, shortMapsLink }

class PlaceInput {
  final PlaceInputKind kind;
  final ParsedCoords? coords;
  final String? url;

  const PlaceInput({required this.kind, this.coords, this.url});

  /// Shown when a recognized Google Maps link has no parseable coordinates.
  static const missingCoordsMessage = 'ไม่พบพิกัดในลิงก์ Google Maps';

  bool get hasCoords => coords != null;
  bool get needsRedirect => kind == PlaceInputKind.shortMapsLink;
  bool get isMapsLinkMissingCoords =>
      kind == PlaceInputKind.mapsLink && coords == null;
}

/// Fallback label when reverse geocoding fails.
String formatCoordLabel(double lat, double lng) {
  String fmt(double v) {
    var s = v.toStringAsFixed(5);
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '');
      if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    }
    return s;
  }

  return 'พิกัด ${fmt(lat)}, ${fmt(lng)}';
}

/// Classifies a field value. Invalid or unrecognized text is [PlaceInputKind.name]
/// so the app can fall through to a normal Nominatim name search.
PlaceInput parsePlaceInput(String raw) {
  final text = raw.trim();
  if (text.isEmpty) {
    return const PlaceInput(kind: PlaceInputKind.name);
  }

  final extracted = extractGoogleMapsUrl(text);
  if (extracted != null) {
    if (isShortGoogleMapsUrl(extracted)) {
      return PlaceInput(kind: PlaceInputKind.shortMapsLink, url: extracted);
    }
    return PlaceInput(
      kind: PlaceInputKind.mapsLink,
      coords: parseGoogleMapsUrl(extracted),
      url: extracted,
    );
  }

  final coords = parseLatLng(text);
  if (coords != null) {
    return PlaceInput(kind: PlaceInputKind.coordinates, coords: coords);
  }
  return const PlaceInput(kind: PlaceInputKind.name);
}

String _normalizeCoordText(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return s;
  if (s.contains('%')) {
    try {
      s = Uri.decodeComponent(s);
    } catch (_) {}
  }
  s = s.replaceAll('\u00b0', ' ').replaceAll('º', ' ').replaceAll('˚', ' ');
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Parses a standalone "lat, lng" (or space-separated) pair.
/// Tolerates whitespace and degree symbols. Returns null if [raw] is not a
/// valid coordinate pair in latitude, longitude order.
ParsedCoords? parseLatLng(String raw, {bool requireEntireString = true}) {
  final s = _normalizeCoordText(raw);
  if (s.isEmpty) return null;

  const pair =
      r'([+-]?\d+(?:\.\d+)?)\s*([NnSs])?\s*(?:[,;]|\s)\s*([+-]?\d+(?:\.\d+)?)\s*([EeWw])?';
  final re = requireEntireString ? RegExp('^$pair\$') : RegExp(pair);
  final m = re.firstMatch(s);
  if (m == null) return null;
  return _coordsFromGroups(m.group(1)!, m.group(2), m.group(3)!, m.group(4));
}

ParsedCoords? _coordsFromGroups(String latS, String? ns, String lngS, String? ew) {
  var lat = double.tryParse(latS);
  var lng = double.tryParse(lngS);
  if (lat == null || lng == null) return null;
  if (ns != null) {
    lat = ns.toUpperCase() == 'S' ? -lat.abs() : lat.abs();
  }
  if (ew != null) {
    lng = ew.toUpperCase() == 'W' ? -lng.abs() : lng.abs();
  }
  return _validCoords(lat, lng);
}

ParsedCoords? parseGoogleMapsUrl(String raw) {
  final text = ensureUrlScheme(raw.trim());
  if (text.isEmpty) return null;

  // Prefer the place pin (!3dLAT!4dLNG) over the viewport /@lat,lng,zoom
  // when both are present. The last pair is the pin in typical URLs.
  final pins = RegExp(r'!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)').allMatches(text);
  if (pins.isNotEmpty) {
    final m = pins.last;
    final c = _validCoords(double.parse(m.group(1)!), double.parse(m.group(2)!));
    if (c != null) return c;
  }

  final at = RegExp(r'/@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)').firstMatch(text);
  if (at != null) {
    final c = _validCoords(double.parse(at.group(1)!), double.parse(at.group(2)!));
    if (c != null) return c;
  }

  // /place/lat,lng  (not /place/Some+Name/)
  final placePath =
      RegExp(r'/place/(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)(?:/|$|\?)').firstMatch(text);
  if (placePath != null) {
    final c = _validCoords(
      double.parse(placePath.group(1)!),
      double.parse(placePath.group(2)!),
    );
    if (c != null) return c;
  }

  final uri = Uri.tryParse(text);
  if (uri != null) {
    const keys = ['q', 'query', 'll', 'destination', 'center', 'daddr', 'sll'];
    for (final key in keys) {
      for (final v in uri.queryParametersAll[key] ?? const <String>[]) {
        final c = parseLatLng(v) ?? parseLatLng(v, requireEntireString: false);
        if (c != null) return c;
      }
    }
    for (final seg in uri.pathSegments) {
      final decoded = Uri.decodeComponent(seg);
      final c = parseLatLng(decoded);
      if (c != null) return c;
    }
  }

  for (final key in ['q', 'query', 'll', 'destination', 'center', 'daddr', 'sll']) {
    final embedded = RegExp(
      '$key=' r'(-?\d+(?:\.\d+)?)(?:%2C|,)\s*(-?\d+(?:\.\d+)?)',
      caseSensitive: false,
    ).firstMatch(text);
    if (embedded != null) {
      final c = _validCoords(
        double.parse(embedded.group(1)!),
        double.parse(embedded.group(2)!),
      );
      if (c != null) return c;
    }
  }
  return null;
}

ParsedCoords? _validCoords(double lat, double lng) {
  if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
  return ParsedCoords(lat, lng);
}

bool _isGoogleHost(String host) {
  final h = host.toLowerCase();
  if (h == 'maps.app.goo.gl' || h == 'goo.gl' || h == 'www.goo.gl') return true;
  if (h == 'g.co' || h == 'www.g.co') return true;
  if (RegExp(r'^(www\.)?google\.[a-z.]+$').hasMatch(h)) return true;
  if (RegExp(r'^maps\.google\.[a-z.]+$').hasMatch(h)) return true;
  if (h.endsWith('.google.com') || h.endsWith('.google.co.th')) return true;
  return false;
}

bool _isMapsUrl(Uri uri) {
  if (uri.host.isEmpty) return false;
  final host = uri.host.toLowerCase();
  if (!_isGoogleHost(host)) return false;
  if (host == 'maps.app.goo.gl') return true;
  if (host == 'goo.gl' || host == 'www.goo.gl' || host == 'g.co' || host == 'www.g.co') {
    return uri.path.toLowerCase().contains('/maps');
  }
  if (host.startsWith('maps.google.')) return true;
  return uri.path.toLowerCase().contains('/maps');
}

bool isShortGoogleMapsUrl(String raw) {
  final url = extractGoogleMapsUrl(raw) ?? ensureUrlScheme(raw.trim());
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  final host = uri.host.toLowerCase();
  if (host == 'maps.app.goo.gl') return true;
  if (host == 'goo.gl' || host == 'www.goo.gl') {
    return uri.path.toLowerCase().startsWith('/maps');
  }
  if (host == 'g.co' || host == 'www.g.co') {
    return uri.path.toLowerCase().contains('/maps');
  }
  return false;
}

String ensureUrlScheme(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return t;
  if (RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(t)) return t;
  return 'https://$t';
}

final _trailingPunct = RegExp(r'[.,;:)]+$');

/// Finds a Google Maps URL in [raw], including share-sheet pastes that mix a
/// title and a link, or a host without a scheme.
String? extractGoogleMapsUrl(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;

  final withScheme = RegExp(r'https?://[^\s<>"]+', caseSensitive: false);
  for (final m in withScheme.allMatches(text)) {
    final candidate = m.group(0)!.replaceAll(_trailingPunct, '');
    final uri = Uri.tryParse(candidate);
    if (uri != null && _isMapsUrl(uri)) return candidate;
  }

  final noScheme = RegExp(
    r'(?:maps\.app\.goo\.gl|goo\.gl/maps|maps\.google\.[a-z.]+|(?:www\.)?google\.[a-z.]+/maps)[^\s<>"]*',
    caseSensitive: false,
  );
  for (final m in noScheme.allMatches(text)) {
    final candidate = ensureUrlScheme(m.group(0)!.replaceAll(_trailingPunct, ''));
    final uri = Uri.tryParse(candidate);
    if (uri != null && _isMapsUrl(uri)) return candidate;
  }
  return null;
}
