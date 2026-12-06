// EV Stations Thailand — Phase 1 MVP: map, route corridor, AC/DC filter. Style ref: PugEV.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:dio_cache_interceptor_file_store/dio_cache_interceptor_file_store.dart';
import 'package:flutter_map_cache/flutter_map_cache.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'place_input.dart';
import 'station_cache.dart';
import 'station_update.dart';

const cream = Color(0xFFF1EEE7), card = Color(0xFFFFFBF3), tan = Color(0xFFB08968), sage = Color(0xFF6E9A62),
    orange = Color(0xFFE07A3F), ink = Color(0xFF2B2620), muted = Color(0xFF7A7166), routeBlue = Color(0xFF2F6BFF);
const corridorKm = 5.0;

Future<CacheStore?> initTileStore() async {
  try {
    final dir = await getTemporaryDirectory();
    return FileCacheStore('${dir.path}/MapTiles');
  } catch (_) {
    return null;
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final tileStore = await initTileStore();
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'EV ไทย',
    theme: ThemeData(
        scaffoldBackgroundColor: cream,
        colorScheme: ColorScheme.fromSeed(seedColor: tan, primary: tan, surface: card),
        fontFamilyFallback: const ['Noto Sans Thai', 'Sarabun']),
    home: Home(tileStore: tileStore)));
}


class St {
  final String id, name, brand, address, province, conn, type;
  final LatLng ll;
  final int? heads;
  St(List j)
      : id = j[0], name = j[1] ?? '', brand = j[2] ?? '', address = j[3] ?? '', province = j[4] ?? '',
        ll = LatLng((j[5] as num).toDouble(), (j[6] as num).toDouble()), heads = j[7] as int?, conn = j[8] ?? '', type = j[9];
  bool get ac => type == 'ac' || type == 'both';
  bool get dc => type == 'dc' || type == 'both';
  double? get maxKw {
    final m = RegExp(r'@([\d.]+)kW').allMatches(conn).map((e) => double.parse(e.group(1)!));
    return m.isEmpty ? null : m.reduce(math.max);
  }
  String get typeLabel => {'ac': 'AC', 'dc': 'DC', 'both': 'AC+DC'}[type] ?? 'ไม่ทราบ';
}

const brandStyle = <String, (Color, String)>{
  'PTT': (Color(0xFF0057B8), 'PTT'), 'EleX': (Color(0xFFF7A600), 'EX'), 'PEA': (Color(0xFF6A1B9A), 'PEA'),
  'EA ': (Color(0xFF00A651), 'EA'), 'SHARGE': (Color(0xFFE53935), 'SG'), 'Evolt': (Color(0xFF00ACC1), 'EV'),
  'Spark': (Color(0xFFFF6D00), 'SP'), 'MEA': (Color(0xFFF57C00), 'MEA'), 'Altervim': (Color(0xFF7CB342), 'AV'),
  'Tesla': (Color(0xFFCC0000), 'T'), 'MG': (Color(0xFF8D6E63), 'MG'),
};
(Color, String) styleOf(String b) {
  for (final e in brandStyle.entries) { if (b.startsWith(e.key)) return e.value; }
  return (const Color(0xFF8A8A8A), b.isEmpty ? '?' : b.substring(0, 1));
}

const acGray = Color(0xFF8E8E93), dcRed = Color(0xFFE31937);
// DC pins use provider brand colour (see DEV_PLAN colour table; many approximate). AC stays gray.
const dcBrandColor = <String, Color>{
  'PTT': Color(0xFF4FC3F7), 'EleX': Color(0xFF154295), 'PEA': Color(0xFF6A1B9A), 'EA ': Color(0xFF00A651),
  'SHARGE': Color(0xFFE53935), 'Evolt': Color(0xFFFD8223), 'Spark': Color(0xFFFF6D00), 'MEA': Color(0xFFFE5000),
  'Altervim': Color(0xFF0DAD4B), 'Tesla': Color(0xFFE31937), 'MG': Color(0xFFC8102E), 'ESPRO': Color(0xFF1E88E5),
  'Phithan': Color(0xFF2E7D32), 'Galvanic': Color(0xFF00897B), 'GAC': Color(0xFF00A3E0), 'CHARGE+': Color(0xFF00C389),
  'Haupcar': Color(0xFF1565C0), 'Tocharge': Color(0xFF3949AB), 'Charge24': Color(0xFF6D4C41), 'EOSVOLT': Color(0xFF5E35B1),
  'Eigen': Color(0xFF00796B), 'PumpCharge': Color(0xFFD81B60), 'One Charge': Color(0xFF263238),
};
Color pinColor(St s) {
  if (!s.dc) return acGray; // AC+DC treated as DC
  for (final e in dcBrandColor.entries) { if (s.brand.startsWith(e.key)) return e.value; }
  return dcRed;
}
Color onColor(Color c) => c.computeLuminance() > .5 ? const Color(0xFF1A1A1A) : Colors.white;

// Tesla-style circular pin with lightning. Color = type (red DC / gray AC, gray outline = unknown).
// Provider shown via small initial badge (colour varies by provider).
// Pin shows first 2 letters of provider name, uppercase (PT, PE, EA, EL, TE...).
const labelOverride = {'CHARGE+': 'C+', 'Charge24': 'C2', 'GAC': 'GA', 'Galvanic': 'GV', 'One Charge': 'OC'};
String brandLetter(String b) {
  for (final e in labelOverride.entries) { if (b.startsWith(e.key)) return e.value; }
  final t = b.replaceAll(RegExp(r'[^A-Za-z0-9]'), ''); return t.isEmpty ? '?' : t.substring(0, math.min(2, t.length)).toUpperCase(); }

Widget pinMarker(St s, {int? number, bool selected = false}) {
  final unk = s.type == 'unknown';
  final sz = selected ? 26.0 : 18.0; // was 40/30 -> ~60%
  return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
    Container(width: sz, height: sz, decoration: BoxDecoration(
        color: unk ? Colors.white : pinColor(s), shape: BoxShape.circle,
        border: Border.all(color: unk ? acGray : Colors.white, width: unk ? 1.5 : 1.2),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 1))]),
      child: Center(child: number != null
          ? Text('$number', style: TextStyle(color: unk ? acGray : Colors.white, fontSize: 9, fontWeight: FontWeight.w800))
          : Text(brandLetter(s.brand), style: TextStyle(color: unk ? acGray : onColor(pinColor(s)), fontSize: selected ? 10 : 7.5, fontWeight: FontWeight.w900, height: 1, letterSpacing: -0.3)))),
  ]);
}


const appUserAgent = 'EVStationsTH/1.0.0 (th.ev.ev_th_map)';
const appHttpHeaders = {
  'User-Agent': appUserAgent,
  'Accept-Language': 'th,en',
  'Accept': 'application/json',
};
DateTime? _lastNominatimAt;

Future<void> _paceNominatim() async {
  if (_lastNominatimAt != null) {
    final wait = const Duration(seconds: 1) - DateTime.now().difference(_lastNominatimAt!);
    if (wait > Duration.zero) await Future.delayed(wait);
  }
  _lastNominatimAt = DateTime.now();
}

bool _isJsonResponse(http.Response r) {
  final ct = (r.headers['content-type'] ?? '').toLowerCase();
  if (ct.contains('json')) return true;
  final body = r.body.trimLeft();
  return body.startsWith('{') || body.startsWith('[');
}

Future<http.Response> appGet(Uri uri, {bool nominatim = false}) async {
  if (nominatim) await _paceNominatim();
  return http.get(uri, headers: appHttpHeaders);
}

const mapsRedirectError = 'ไม่สามารถเปิดลิงก์ Google Maps ได้ กรุณาลองใหม่หรือวางพิกัดโดยตรง';

/// Follows HTTP redirects for a user-pasted short Google Maps link. No API key.
Future<String> resolveMapsRedirects(String url, {int maxHops = 8}) async {
  var current = Uri.parse(ensureUrlScheme(url.trim()));
  final client = http.Client();
  try {
    for (var i = 0; i < maxHops; i++) {
      if (current.scheme != 'http' && current.scheme != 'https') break;
      final req = http.Request('GET', current)
        ..followRedirects = false
        ..headers['User-Agent'] = appUserAgent
        ..headers['Accept-Language'] = 'th,en'
        ..headers['Accept'] = 'text/html,application/xhtml+xml;q=0.9,*/*;q=0.8';
      final resp = await client.send(req).timeout(const Duration(seconds: 10));
      await resp.stream.drain().timeout(const Duration(seconds: 10));
      final loc = resp.headers['location'];
      if (loc != null && loc.isNotEmpty && resp.statusCode >= 300 && resp.statusCode < 400) {
        current = current.resolve(loc);
        continue;
      }
      break;
    }
    return current.toString();
  } finally {
    client.close();
  }
}


const currentLocLabel = 'ตำแหน่งปัจจุบัน';
const histLimit = 10;
const fromHistKey = 'route_from_history';
const toHistKey = 'route_to_history';

class SavedPlace {
  final String name;
  final double lat, lon;
  SavedPlace(this.name, this.lat, this.lon);
  LatLng get ll => LatLng(lat, lon);
  Map<String, dynamic> toJson() => {'name': name, 'lat': lat, 'lon': lon};
  factory SavedPlace.fromJson(Map<String, dynamic> j) =>
      SavedPlace(j['name'] as String, (j['lat'] as num).toDouble(), (j['lon'] as num).toDouble());
}

class Home extends StatefulWidget {
  final CacheStore? tileStore;
  const Home({super.key, this.tileStore});
  @override
  State<Home> createState() => _Home();
}

class _Home extends State<Home> {
  final mc = MapController();
  final dist = const Distance();
  List<St> all = [];
  // On open: NO pins (base map only). User turns DC and/or AC on via toggles.
  bool showDC = false, showAC = false;
  // 6-region outlines (geoBoundaries THA ADM1 / OSM, ODbL 1.0, dissolved) - on by default
  bool showRegions = true;
  List<(String, String, LatLng, List<List<LatLng>>)> regions = [];
  static const regionColor = {'north': Color(0xFF8E24AA), 'central': Color(0xFFD81B60), 'northeast': Color(0xFFF57C00),
    'south': Color(0xFF00897B), 'east': Color(0xFF1E88E5), 'west': Color(0xFF6D4C41)};
  String get type => '${showDC ? 'dc' : ''}${showAC ? 'ac' : ''}';
  bool routeMode = false, busy = false;
  final fromC = TextEditingController(), toC = TextEditingController();
  final fromFocus = FocusNode(), toFocus = FocusNode();
  List<SavedPlace> fromHist = [], toHist = [];
  LatLng? fromLl, toLl;
  bool fromIsCurrent = false, toIsCurrent = false;
  bool fromOpen = false, toOpen = false;
  List<LatLng> route = [];
  double routeKm = 0;
  List<(St, double)> onRoute = [];
  int segment = 0; // 0 all,1 ต้น,2 กลาง,3 ปลาย
  String? err;
  String _stationBody = '';
  bool _checkingStations = false;
  StationCacheStore? _stationStore;

  @override
  void initState() {
    super.initState();
    fromFocus.addListener(() { if (fromFocus.hasFocus) setState(() { fromOpen = true; toOpen = false; }); });
    toFocus.addListener(() { if (toFocus.hasFocus) setState(() { toOpen = true; fromOpen = false; }); });
    loadHistory();
    rootBundle.loadString('assets/regions.json').then((s) => setState(() => regions = [
      for (final r in jsonDecode(s) as List) (r['id'] as String, r['name'] as String, LatLng((r['label'][0] as num).toDouble(), (r['label'][1] as num).toDouble()),
        [for (final ring in r['rings'] as List) [for (final p in ring as List) LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble())]])]));
    loadStations();
  }

  Future<void> loadStations() async {
    final bundled = await rootBundle.loadString('assets/stations.json');
    var body = bundled;
    try {
      _stationStore ??= await openStationCacheStore();
      final cached = await _stationStore?.readStations();
      if (cached != null && validateStationPayload(cached).ok) body = cached;
    } catch (_) {}
    if (!mounted) return;
    _replaceStations(body);
    // deep link: ?type=ac|dc|both&from=..&to=..
    final q = Uri.base.queryParameters;
    final t = q['type'];
    if (t != null) setState(() { showDC = t == 'dc' || t == 'both'; showAC = t == 'ac' || t == 'both'; });
    // ?view=lat,lng,zoom  (for screenshots / sharing)
    final v = q['view']?.split(',').map(double.tryParse).toList();
    if (v != null && v.length == 3 && !v.contains(null)) mc.move(LatLng(v[0]!, v[1]!), v[2]!);
    if (q['select'] != null) { final st = all.where((e) => e.id == q['select']).firstOrNull; if (st != null) { if (q['nav'] == '1') { navigate(st); } else { Future.delayed(const Duration(milliseconds: 500), () => details(st)); } } }
    if (q['from'] != null && q['to'] != null) { fromC.text = q['from']!; toC.text = q['to']!; setState(() => routeMode = true); findRoute(); }
    unawaited(checkStationUpdate(manual: false));
  }

  void _replaceStations(String body) {
    final list = (jsonDecode(body) as List).map((e) => St(e)).toList();
    setState(() {
      _stationBody = body;
      all = list;
      if (selected != null && !list.any((s) => s.id == selected!.id)) selected = null;
    });
  }

  Future<StationHttpResponse> _stationHttpGet(Uri uri, {Map<String, String>? headers}) async {
    final resp = await http.get(uri, headers: {...appHttpHeaders, ...?headers}).timeout(const Duration(seconds: 30));
    return StationHttpResponse(statusCode: resp.statusCode, bodyBytes: resp.bodyBytes, headers: resp.headers);
  }

  Future<void> checkStationUpdate({required bool manual}) async {
    if (_checkingStations || _stationBody.isEmpty) return;
    setState(() => _checkingStations = true);
    try {
      _stationStore ??= await openStationCacheStore();
      final store = _stationStore;
      if (store == null || !mounted) return;
      final result = await StationUpdater(get: _stationHttpGet, store: store).check(currentBody: _stationBody, manual: manual);
      if (!mounted) return;
      if (result.status == StationUpdateStatus.updated && result.stationsJson != null) {
        _replaceStations(result.stationsJson!);
      }
      final notice = result.notice;
      if (notice != null) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(notice)));
      }
    } catch (_) {
      // Keep the stations already on screen. The next check tries again.
    } finally {
      if (mounted) setState(() => _checkingStations = false);
    }
  }

  bool pass(St s) {
    if (showDC && s.dc) return true;
    if (showAC && (s.ac || s.type == 'unknown')) return true; // unknown shown only with AC on
    return false;
  }
  List<St> get vis => all.where(pass).toList();

  Future<LatLng?> geo(String q) async {
    final query = q.trim();
    if (query.isEmpty) return null;
    final r = await appGet(Uri.parse('https://nominatim.openstreetmap.org/search?format=json&countrycodes=th&limit=1&q=${Uri.encodeComponent(query)}'), nominatim: true);
    if (r.statusCode != 200 || !_isJsonResponse(r)) throw 'ค้นหาตำแหน่งไม่สำเร็จ กรุณาลองใหม่ภายหลัง';
    final l = jsonDecode(r.body);
    if (l is! List) throw 'ค้นหาตำแหน่งไม่สำเร็จ กรุณาลองใหม่ภายหลัง';
    return l.isEmpty ? null : LatLng(double.parse(l[0]['lat']), double.parse(l[0]['lon']));
  }

  Future<String?> reverseGeo(LatLng ll) async {
    final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=${ll.latitude}&lon=${ll.longitude}');
    final r = await appGet(uri, nominatim: true);
    if (r.statusCode != 200 || !_isJsonResponse(r)) return null;
    final body = jsonDecode(r.body);
    if (body is! Map) return null;
    final name = body['display_name'];
    if (name is String && name.trim().isNotEmpty) return name.trim();
    return null;
  }

  Future<LatLng> applyParsedCoords(bool isFrom, ParsedCoords coords) async {
    final ll = LatLng(coords.lat, coords.lng);
    var name = formatCoordLabel(coords.lat, coords.lng);
    try {
      final found = await reverseGeo(ll);
      if (found != null && found.isNotEmpty) name = found;
    } catch (_) {}
    if (mounted) {
      setState(() {
        if (isFrom) {
          fromC.text = name;
          fromLl = ll;
          fromIsCurrent = false;
        } else {
          toC.text = name;
          toLl = ll;
          toIsCurrent = false;
        }
      });
    }
    await addHistory(isFrom, SavedPlace(name, ll.latitude, ll.longitude));
    return ll;
  }

  Future<LatLng> resolveMapsOrCoords(bool isFrom, PlaceInput parsed) async {
    ParsedCoords? coords = parsed.coords;
    if (parsed.needsRedirect) {
      final url = parsed.url;
      if (url == null || url.isEmpty) throw PlaceInput.missingCoordsMessage;
      final String finalUrl;
      try {
        finalUrl = await resolveMapsRedirects(url);
      } catch (_) {
        throw mapsRedirectError;
      }
      coords = parseGoogleMapsUrl(finalUrl);
      if (coords == null) throw PlaceInput.missingCoordsMessage;
    } else if (parsed.isMapsLinkMissingCoords) {
      throw PlaceInput.missingCoordsMessage;
    }
    if (coords == null) throw PlaceInput.missingCoordsMessage;
    return applyParsedCoords(isFrom, coords);
  }


  @override
  void dispose() {
    fromC.dispose();
    toC.dispose();
    fromFocus.dispose();
    toFocus.dispose();
    super.dispose();
  }

  List<SavedPlace> decodeHist(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      return [for (final e in jsonDecode(raw) as List) SavedPlace.fromJson(e as Map<String, dynamic>)];
    } catch (_) {
      return [];
    }
  }

  Future<void> loadHistory() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      fromHist = decodeHist(p.getString(fromHistKey));
      toHist = decodeHist(p.getString(toHistKey));
    });
  }

  Future<void> saveHistory() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(fromHistKey, jsonEncode([for (final e in fromHist) e.toJson()]));
    await p.setString(toHistKey, jsonEncode([for (final e in toHist) e.toJson()]));
  }

  Future<void> addHistory(bool isFrom, SavedPlace place) async {
    if (place.name.trim().isEmpty || place.name == currentLocLabel) return;
    final list = isFrom ? fromHist : toHist;
    list.removeWhere((e) => e.name.toLowerCase() == place.name.toLowerCase());
    list.insert(0, place);
    if (list.length > histLimit) list.removeRange(histLimit, list.length);
    if (mounted) setState(() {});
    await saveHistory();
  }

  Future<void> removeHistory(bool isFrom, SavedPlace place) async {
    final list = isFrom ? fromHist : toHist;
    list.removeWhere((e) => e.name == place.name && e.lat == place.lat && e.lon == place.lon);
    if (mounted) setState(() {});
    await saveHistory();
  }

  Future<void> clearHistory(bool isFrom) async {
    if (isFrom) {
      fromHist = [];
    } else {
      toHist = [];
    }
    if (mounted) setState(() {});
    await saveHistory();
  }

  Future<void> pickCurrent(bool isFrom) async {
    final pos = await currentPosition();
    if (pos == null || !mounted) return;
    final ll = LatLng(pos.latitude, pos.longitude);
    setState(() {
      myLoc = ll;
      if (isFrom) {
        fromC.text = currentLocLabel;
        fromLl = ll;
        fromIsCurrent = true;
        fromOpen = false;
        fromFocus.unfocus();
      } else {
        toC.text = currentLocLabel;
        toLl = ll;
        toIsCurrent = true;
        toOpen = false;
        toFocus.unfocus();
      }
    });
  }

  void pickHistory(bool isFrom, SavedPlace place) {
    setState(() {
      if (isFrom) {
        fromC.text = place.name;
        fromLl = place.ll;
        fromIsCurrent = false;
        fromOpen = false;
        fromFocus.unfocus();
      } else {
        toC.text = place.name;
        toLl = place.ll;
        toIsCurrent = false;
        toOpen = false;
        toFocus.unfocus();
      }
    });
  }

  void onPlaceEdited(bool isFrom, String text) {
    setState(() {
      if (isFrom) {
        if (fromIsCurrent && text != currentLocLabel) fromIsCurrent = false;
        if (!fromIsCurrent) fromLl = null;
        fromOpen = true;
      } else {
        if (toIsCurrent && text != currentLocLabel) toIsCurrent = false;
        if (!toIsCurrent) toLl = null;
        toOpen = true;
      }
    });
  }

  Future<LatLng?> resolvePlace(bool isFrom) async {
    final text = (isFrom ? fromC.text : toC.text).trim();
    final isCurrent = isFrom ? fromIsCurrent : toIsCurrent;
    final cached = isFrom ? fromLl : toLl;
    final hist = isFrom ? fromHist : toHist;
    if (isCurrent || text == currentLocLabel) {
      final pos = await currentPosition();
      if (pos == null) return null;
      final ll = LatLng(pos.latitude, pos.longitude);
      if (mounted) {
        setState(() {
          myLoc = ll;
          if (isFrom) {
            fromLl = ll;
            fromIsCurrent = true;
            fromC.text = currentLocLabel;
          } else {
            toLl = ll;
            toIsCurrent = true;
            toC.text = currentLocLabel;
          }
        });
      }
      return ll;
    }
    if (cached != null) return cached;
    for (final h in hist) {
      if (h.name.toLowerCase() == text.toLowerCase()) {
        if (mounted) setState(() { if (isFrom) fromLl = h.ll; else toLl = h.ll; });
        return h.ll;
      }
    }
    if (text.isEmpty) return null;
    final parsed = parsePlaceInput(text);
    if (parsed.kind != PlaceInputKind.name) {
      return await resolveMapsOrCoords(isFrom, parsed);
    }
    final ll = await geo(text);
    if (ll != null) await addHistory(isFrom, SavedPlace(text, ll.latitude, ll.longitude));
    return ll;
  }

  Widget placeField({required bool isFrom, required String hint, required IconData icon, required Color iconColor, ValueChanged<String>? onSubmitted}) {
    final c = isFrom ? fromC : toC;
    final focus = isFrom ? fromFocus : toFocus;
    final hist = isFrom ? fromHist : toHist;
    final open = isFrom ? fromOpen : toOpen;
    final group = isFrom ? 'from-place' : 'to-place';
    final q = c.text.trim().toLowerCase();
    final filtered = (q.isEmpty || q == currentLocLabel.toLowerCase())
        ? hist
        : hist.where((e) => e.name.toLowerCase().contains(q)).toList();
    return TapRegion(
      groupId: group,
      onTapOutside: (_) {
        if (open) setState(() { if (isFrom) fromOpen = false; else toOpen = false; focus.unfocus(); });
      },
      child: Column(children: [
        TextField(
          controller: c,
          focusNode: focus,
          decoration: InputDecoration(hintText: hint, hintStyle: const TextStyle(fontSize: 13, color: muted), prefixIcon: Icon(icon, color: iconColor), isDense: true),
          onChanged: (v) => onPlaceEdited(isFrom, v),
          onTap: () => setState(() { if (isFrom) { fromOpen = true; toOpen = false; } else { toOpen = true; fromOpen = false; } }),
          onSubmitted: onSubmitted,
        ),
        if (open) Material(
          color: Colors.white,
          elevation: 1,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              children: [
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.my_location, color: ink, size: 20),
                  title: const Text(currentLocLabel),
                  onTap: () => pickCurrent(isFrom),
                ),
                for (final h in filtered)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.history, color: muted, size: 20),
                    title: Text(h.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      tooltip: 'ลบ',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      onPressed: () => removeHistory(isFrom, h),
                    ),
                    onTap: () => pickHistory(isFrom, h),
                  ),
                if (hist.isNotEmpty)
                  ListTile(
                    dense: true,
                    title: const Text('ล้างประวัติ', style: TextStyle(color: Colors.redAccent, fontSize: 13, fontWeight: FontWeight.w600)),
                    onTap: () => clearHistory(isFrom),
                  ),
              ],
            ),
          ),
        ),
      ]),
    );
  }

  Future<void> findRoute() async {
    setState(() { busy = true; err = null; });
    try {
      final a = await resolvePlace(true), b = await resolvePlace(false);
      if (a == null || b == null) throw 'หาตำแหน่งต้นทาง/ปลายทางไม่พบ';
      final r = await appGet(Uri.parse('https://router.project-osrm.org/route/v1/driving/${a.longitude},${a.latitude};${b.longitude},${b.latitude}?overview=full&geometries=geojson'));
      if (r.statusCode != 200 || !_isJsonResponse(r)) throw 'ค้นหาเส้นทางไม่สำเร็จ กรุณาลองใหม่ภายหลัง';
      final body = jsonDecode(r.body);
      if (body is! Map || body['routes'] is! List || (body['routes'] as List).isEmpty) throw 'ค้นหาเส้นทางไม่สำเร็จ กรุณาลองใหม่ภายหลัง';
      final rt = body['routes'][0];
      final pts = (rt['geometry']['coordinates'] as List).map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble())).toList();
      final smp = <LatLng>[for (var i = 0; i < pts.length; i += 5) pts[i], pts.last];
      final cum = <double>[0];
      for (var i = 1; i < smp.length; i++) { cum.add(cum[i - 1] + dist(smp[i - 1], smp[i])); }
      final res = <(St, double)>[];
      for (final s in all) {
        double best = 1e12; int bi = 0;
        for (var i = 0; i < smp.length; i++) { final d = dist(smp[i], s.ll); if (d < best) { best = d; bi = i; } }
        if (best <= corridorKm * 1000) res.add((s, cum[bi] / 1000));
      }
      res.sort((x, y) => x.$2.compareTo(y.$2));
      setState(() { route = pts; routeKm = (rt['distance'] as num) / 1000; onRoute = res; segment = 0; });
      mc.fitCamera(CameraFit.bounds(bounds: LatLngBounds.fromPoints(pts), padding: const EdgeInsets.fromLTRB(40, 200, 40, 320)));
    } catch (e) { setState(() => err = e is String ? e : 'ค้นหาเส้นทางไม่สำเร็จ กรุณาลองใหม่'); }
    setState(() => busy = false);
  }

  List<(St, double)> get routeVis {
    final l = onRoute.where((e) => pass(e.$1)).toList();
    if (segment == 0) return l;
    final third = routeKm / 3;
    return l.where((e) => (e.$2 / third).floor().clamp(0, 2) == segment - 1).toList();
  }
  int segCount(int sg) {
    final l = onRoute.where((e) => pass(e.$1));
    if (sg == 0) return l.length;
    return l.where((e) => (e.$2 / (routeKm / 3)).floor().clamp(0, 2) == sg - 1).length;
  }

  St? selected;
  List<LatLng> navRoute = [];
  String? navInfo;
  LatLng? myLoc;

  // Smoothly animate the camera to a point (simple tween, no extra package).
  Future<void> animateTo(LatLng t, double z) async {
    final c0 = mc.camera.center, z0 = mc.camera.zoom;
    const steps = 20;
    for (var i = 1; i <= steps; i++) {
      final k = Curves.easeInOut.transform(i / steps);
      mc.move(LatLng(c0.latitude + (t.latitude - c0.latitude) * k, c0.longitude + (t.longitude - c0.longitude) * k), z0 + (z - z0) * k);
      await Future.delayed(const Duration(milliseconds: 16));
    }
  }

  void showErr(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<Position?> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      showErr('กรุณาเปิด GPS (บริการตำแหน่ง) ก่อน');
      return null;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied) {
      showErr('ไม่ได้รับอนุญาตให้ใช้ตำแหน่ง');
      return null;
    }
    if (perm == LocationPermission.deniedForever) {
      showErr('ไม่ได้รับอนุญาตให้ใช้ตำแหน่ง กรุณาเปิดสิทธิ์ตำแหน่งในการตั้งค่า');
      return null;
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
    } on TimeoutException {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return last;
      showErr('หาตำแหน่งไม่สำเร็จ หมดเวลารอ GPS');
      return null;
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return last;
      showErr('หาตำแหน่งไม่สำเร็จ');
      return null;
    }
  }

  Future<void> goToMyLocation() async {
    final p = await currentPosition();
    if (p == null || !mounted) return;
    final ll = LatLng(p.latitude, p.longitude);
    setState(() => myLoc = ll);
    await animateTo(ll, 14);
  }

  Future<void> navigate(St s) async {
    setState(() { navInfo = 'กำลังหาตำแหน่งของคุณ…'; });
    try {
      final p = await currentPosition();
      if (p == null) { setState(() => navInfo = 'นำทางไม่สำเร็จ: หาตำแหน่งของคุณไม่พบ'); return; }
      final r = await appGet(Uri.parse('https://router.project-osrm.org/route/v1/driving/${p.longitude},${p.latitude};${s.ll.longitude},${s.ll.latitude}?overview=full&geometries=geojson'));
      if (r.statusCode != 200 || !_isJsonResponse(r)) throw 'ค้นหาเส้นทางไม่สำเร็จ';
      final body = jsonDecode(r.body);
      if (body is! Map || body['routes'] is! List || (body['routes'] as List).isEmpty) throw 'ค้นหาเส้นทางไม่สำเร็จ';
      final rt = body['routes'][0];
      final pts = (rt['geometry']['coordinates'] as List).map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble())).toList();
      setState(() { navRoute = pts; navInfo = 'นำทางไป ${s.name}: ${((rt['distance'] as num) / 1000).toStringAsFixed(1)} กม. · ~${((rt['duration'] as num) / 60).round()} นาที'; });
      mc.fitCamera(CameraFit.bounds(bounds: LatLngBounds.fromPoints(pts), padding: const EdgeInsets.fromLTRB(40, 160, 40, 120)));
    } catch (e) { setState(() => navInfo = 'นำทางไม่สำเร็จ: ${e is String ? e : 'กรุณาลองใหม่'}'); }
  }

  Future<void> details(St s) async {
    setState(() => selected = s);
    await animateTo(s.ll, math.max(mc.camera.zoom, 15));
    if (!mounted) return;
    final typeText = {'ac': 'AC', 'dc': 'DC', 'both': 'DC + AC'}[s.type] ?? 'ไม่ทราบประเภท';
    await showModalBottomSheet(context: context, backgroundColor: Colors.white, showDragHandle: true, barrierColor: Colors.black12,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(padding: const EdgeInsets.fromLTRB(22, 0, 22, 22), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.dc ? 'สถานีชาร์จ DC' : s.type == 'ac' ? 'สถานีชาร์จ AC' : 'สถานีชาร์จ', style: TextStyle(color: s.dc ? dcRed : muted, fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(height: 2),
        Text(s.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: ink, height: 1.25)),
        const SizedBox(height: 4),
        Text(s.brand, style: const TextStyle(color: muted, fontSize: 14)),
        const SizedBox(height: 14),
        row(Icons.place_outlined, '${s.address}${s.province.isNotEmpty && !s.address.contains(s.province) ? ' · ${s.province}' : ''}'),
        row(Icons.schedule, 'เวลาให้บริการ: ไม่มีข้อมูล'),
        row(Icons.ev_station, '$typeText · ${s.heads ?? '?'} หัวชาร์จ${s.maxKw != null ? ' · สูงสุด ${s.maxKw!.round()} kW' : ''}'),
        if (s.conn.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 30, bottom: 6), child: Text(s.conn.replaceAll('_', ' ').replaceAll('; ', ' · '), style: const TextStyle(color: muted, fontSize: 12))),
        const Text('สถานะเรียลไทม์: ไม่มีข้อมูลสาธารณะ', style: TextStyle(fontSize: 12, color: muted)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF3E3E42), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              onPressed: () { Navigator.pop(ctx); navigate(s); }, icon: const Icon(Icons.navigation), label: const Text('นำทาง'))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton.icon(style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), foregroundColor: ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              onPressed: () => launchUrl(Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${s.ll.latitude},${s.ll.longitude}'), mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.map_outlined), label: const Text('Google Maps'))),
        ]),
      ])));
    if (mounted) setState(() => selected = null);
  }

  Widget row(IconData i, String t) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(i, size: 20, color: muted), const SizedBox(width: 10), Expanded(child: Text(t, style: const TextStyle(fontSize: 15, color: ink)))]));

  Widget stat(String v, String l, {Color color = ink}) => Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Column(children: [
        Text(v, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
        Text(l, style: const TextStyle(fontSize: 11, color: muted))])));

  Widget chip(String label, bool on, ValueChanged<bool> set, {IconData? icon}) {
    return Padding(padding: const EdgeInsets.only(right: 8), child: FilterChip(
        selected: on, showCheckmark: false, onSelected: (v) => setState(() => set(v)),
        avatar: icon == null ? null : Icon(icon, size: 16, color: on ? Colors.white : ink),
        label: Text(label), labelStyle: TextStyle(color: on ? Colors.white : ink, fontWeight: FontWeight.w600),
        selectedColor: tan, backgroundColor: card, side: const BorderSide(color: Color(0xFFE2D9CB)),
        shape: const StadiumBorder()));
  }

  Widget typeChips() => Row(children: [chip('DC', showDC, (v) => showDC = v, icon: Icons.bolt), chip('AC', showAC, (v) => showAC = v, icon: Icons.power), chip('ภาค', showRegions, (v) => showRegions = v, icon: Icons.map_outlined)]);

  @override
  Widget build(BuildContext context) {
    final rv = routeMode && onRoute.isNotEmpty;
    final markers = rv
        ? [for (var i = 0; i < routeVis.length; i++) Marker(point: routeVis[i].$1.ll, width: 32, height: 32, // transparent hit area >=32px
            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => details(routeVis[i].$1), child: pinMarker(routeVis[i].$1)))]
        : [for (final s in vis) Marker(point: s.ll, width: 32, height: 32, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => details(s), child: pinMarker(s)))];
    return Scaffold(body: Stack(children: [
      FlutterMap(mapController: mc, options: const MapOptions(initialCenter: LatLng(13.75, 100.55), initialZoom: 11, minZoom: 5, maxZoom: 18,
          // pinch, scroll-wheel, double-tap, drag, fling: all enabled in every mode (incl. route)
          interactionOptions: InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate)),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'th.ev.ev_th_map',
            keepBuffer: 4,
            panBuffer: 2,
            tileDisplay: const TileDisplay.instantaneous(),
            tileProvider: widget.tileStore == null
                ? NetworkTileProvider()
                : CachedTileProvider(
                    store: widget.tileStore!,
                    maxStale: const Duration(days: 30),
                    cachePolicy: CachePolicy.forceCache,
                  ),
          ),
          if (showRegions && regions.isNotEmpty) PolylineLayer(polylines: [
            for (final r in regions) for (final ring in r.$4)
              Polyline(points: ring, color: regionColor[r.$1]!, strokeWidth: 2.5, borderColor: Colors.white70, borderStrokeWidth: 1)]),
          MarkerClusterLayerWidget(key: ValueKey('$type$rv$segment${markers.length}'), options: MarkerClusterLayerOptions(
            maxClusterRadius: rv ? 12 : 60, size: const Size(30, 30), markers: markers, disableClusteringAtZoom: rv ? 11 : 15,
            builder: (_, ms) => Container(decoration: BoxDecoration(color: tan, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)]),
              child: Center(child: Text('${ms.length}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)))))),
          // route drawn ABOVE cluster bubbles/pins, with white outline so it stays visible
          if (navRoute.isNotEmpty) PolylineLayer(polylines: [Polyline(points: navRoute, color: const Color(0xFF3E3E42), strokeWidth: 5, borderColor: Colors.white, borderStrokeWidth: 2)]),
          if (rv) PolylineLayer(polylines: [Polyline(points: route, color: routeBlue.withValues(alpha: .9), strokeWidth: 5, borderColor: Colors.white, borderStrokeWidth: 2)]),
          if (showRegions && regions.isNotEmpty) MarkerLayer(markers: [
            for (final r in regions) Marker(point: r.$3, width: 150, height: 26, child: IgnorePointer(child: Center(child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .85), borderRadius: BorderRadius.circular(10), border: Border.all(color: regionColor[r.$1]!, width: 1.5)),
              child: Text('ภาค${r.$2}', style: TextStyle(color: regionColor[r.$1]!, fontSize: 12, fontWeight: FontWeight.w800))))))]),
          if (selected != null) MarkerLayer(markers: [Marker(point: selected!.ll, width: 32, height: 32, child: pinMarker(selected!, selected: true))]),
          if (myLoc != null) MarkerLayer(markers: [Marker(point: myLoc!, width: 22, height: 22, child: IgnorePointer(child: Container(
            decoration: BoxDecoration(color: const Color(0xFF2F6BFF), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)]))))]),
          const RichAttributionWidget(attributions: [TextSourceAttribution('© OpenStreetMap contributors')]),
        ]),
      SafeArea(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!routeMode) Material(color: card, elevation: 3, borderRadius: BorderRadius.circular(28), child: ListTile(
            leading: const Text('⚡❤', style: TextStyle(fontSize: 20)),
            title: Text(all.isEmpty ? 'กำลังโหลด…' : 'สถานีชาร์จ EV ทั่วไทย · ${vis.length} สถานี', style: const TextStyle(color: ink, fontWeight: FontWeight.w600)),
            trailing: IconButton(icon: const Icon(Icons.alt_route, color: tan), tooltip: 'เส้นทาง', onPressed: () => setState(() => routeMode = true)))),
        if (routeMode) Material(color: card, elevation: 3, borderRadius: BorderRadius.circular(20), child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [
          Row(children: [IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => setState(() { routeMode = false; onRoute = []; route = []; })),
            Expanded(child: Column(children: [
              placeField(isFrom: true, hint: 'ชื่อสถานที่ / ลิงก์ Google Maps / ละติจูด, ลองจิจูด', icon: Icons.trip_origin, iconColor: sage),
              placeField(isFrom: false, hint: 'ชื่อสถานที่ / ลิงก์ Google Maps / ละติจูด, ลองจิจูด', icon: Icons.place, iconColor: orange, onSubmitted: (_) => findRoute()),
            ]))]),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: FilledButton(style: FilledButton.styleFrom(backgroundColor: tan, shape: const StadiumBorder()),
              onPressed: busy ? null : findRoute, child: Text(busy ? 'กำลังค้นหา…' : 'หาสถานีตามเส้นทาง'))),
          if (err != null) Text(err!, style: const TextStyle(color: Colors.red)),
        ]))),
        const SizedBox(height: 10),
        if (navInfo != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Material(color: Colors.white, elevation: 2, borderRadius: BorderRadius.circular(12), child: ListTile(dense: true, leading: const Icon(Icons.navigation, color: ink), title: Text(navInfo!), trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() { navInfo = null; navRoute = []; }))))),
        if (!rv) SingleChildScrollView(scrollDirection: Axis.horizontal, child: typeChips()),
      ]))),
      Positioned(right: 12, bottom: rv ? 380 : 24, child: Column(children: [
        FloatingActionButton.small(heroTag: 'upd', backgroundColor: Colors.white, tooltip: 'ตรวจอัปเดตข้อมูล', onPressed: _checkingStations ? null : () => checkStationUpdate(manual: true), child: const Icon(Icons.cloud_sync, color: ink)),
        FloatingActionButton.small(heroTag: 'loc', backgroundColor: Colors.white, tooltip: 'ตำแหน่งของฉัน', onPressed: goToMyLocation, child: const Icon(Icons.my_location, color: ink)),
        FloatingActionButton.small(heroTag: 'zi', backgroundColor: Colors.white, tooltip: 'ซูมเข้า', onPressed: () => animateTo(mc.camera.center, math.min(18, mc.camera.zoom + 1)), child: const Icon(Icons.add, color: ink)),
        FloatingActionButton.small(heroTag: 'zo', backgroundColor: Colors.white, tooltip: 'ซูมออก', onPressed: () => animateTo(mc.camera.center, math.max(5, mc.camera.zoom - 1)), child: const Icon(Icons.remove, color: ink)),
      ])),
      if (rv) DraggableScrollableSheet(initialChildSize: .42, minChildSize: .15, maxChildSize: .9, builder: (_, sc) => Container(
        decoration: const BoxDecoration(color: card, borderRadius: BorderRadius.vertical(top: Radius.circular(24)), boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 12)]),
        child: ListView(controller: sc, padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 10),
          Text('${segCount(0)} สถานี', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink)),
          Text('ตามเส้นทาง ${routeKm.round()} กม. · แนว ±${corridorKm.round()} กม. · เรียงตามระยะ · ${routeVis.fold<int>(0, (a, e) => a + (e.$1.heads ?? 0))} หัว', style: const TextStyle(color: muted)),
          const SizedBox(height: 8), typeChips(), const SizedBox(height: 8),
          Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(color: const Color(0xFFE9E3D8), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [for (final (i, l) in [(0, 'ทุกช่วง'), (1, 'ต้น'), (2, 'กลาง'), (3, 'ปลาย')]) Expanded(child: GestureDetector(onTap: () => setState(() => segment = i),
              child: Container(padding: const EdgeInsets.symmetric(vertical: 6), decoration: BoxDecoration(color: segment == i ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                child: Column(children: [Text(l, style: TextStyle(fontWeight: segment == i ? FontWeight.w700 : FontWeight.w400)), Text('${segCount(i)}', style: const TextStyle(fontSize: 11, color: muted))]))))])),
          const SizedBox(height: 8),
          for (var i = 0; i < routeVis.length; i++) Card(color: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFEDE6DA))),
            child: ListTile(onTap: () { mc.move(routeVis[i].$1.ll, 15); details(routeVis[i].$1); },
              leading: SizedBox(width: 34, height: 34, child: pinMarker(routeVis[i].$1, number: i + 1)),
              title: Text(routeVis[i].$1.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${routeVis[i].$1.brand.split(' (').first} · ${routeVis[i].$1.heads ?? '?'} หัว · ${routeVis[i].$1.typeLabel}'),
              trailing: Text('${routeVis[i].$2.round()} กม.', style: const TextStyle(fontWeight: FontWeight.w700)))),
        ]))),
    ]));
  }
}
