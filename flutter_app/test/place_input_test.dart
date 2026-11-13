import 'package:ev_th_map/place_input.dart';
import 'package:flutter_test/flutter_test.dart';

void expectCoords(PlaceInput input, double lat, double lng, {PlaceInputKind? kind}) {
  expect(input.coords, isNotNull, reason: 'expected coordinates, got ${input.kind}');
  expect(input.coords!.lat, closeTo(lat, 1e-9));
  expect(input.coords!.lng, closeTo(lng, 1e-9));
  if (kind != null) expect(input.kind, kind);
}

void main() {
  group('parseLatLng / direct coordinates', () {
    test('comma-separated latitude, longitude', () {
      expectCoords(
        parsePlaceInput('12.630449, 101.49597'),
        12.630449,
        101.49597,
        kind: PlaceInputKind.coordinates,
      );
    });

    test('comma without space', () {
      expectCoords(parsePlaceInput('12.630449,101.49597'), 12.630449, 101.49597);
    });

    test('space-separated', () {
      expectCoords(parsePlaceInput('12.630449 101.49597'), 12.630449, 101.49597);
    });

    test('tolerates extra whitespace', () {
      expectCoords(parsePlaceInput('  12.630449 ,   101.49597  '), 12.630449, 101.49597);
    });

    test('tolerates degree symbols', () {
      expectCoords(parsePlaceInput('12.630449°, 101.49597°'), 12.630449, 101.49597);
    });

    test('tolerates N/E hemisphere letters', () {
      expectCoords(parsePlaceInput('12.630449° N, 101.49597° E'), 12.630449, 101.49597);
    });

    test('applies S/W signs', () {
      expectCoords(parsePlaceInput('13.75 S, 100.5 W'), -13.75, -100.5);
    });

    test('semicolon separator', () {
      expectCoords(parsePlaceInput('13.520786; 99.963528'), 13.520786, 99.963528);
    });

    test('rejects latitude out of range', () {
      expect(parsePlaceInput('91.0, 100.0').kind, PlaceInputKind.name);
      expect(parsePlaceInput('91.0, 100.0').coords, isNull);
    });

    test('rejects longitude out of range', () {
      expect(parsePlaceInput('13.0, 181.0').kind, PlaceInputKind.name);
    });

    test('accepts valid extremes', () {
      expectCoords(parsePlaceInput('-90, 180'), -90, 180);
      expectCoords(parsePlaceInput('90, -180'), 90, -180);
    });
  });

  group('Google Maps URLs', () {
    test('prefers !3d!4d place pin over @ viewport', () {
      const url =
          'https://www.google.com/maps/place/Bari+Lamai+Resort/@12.6304,101.4935,17z/data=!3m1!4b1!4m6!3m5!1s0x0:0x0!8m2!3d12.630449!4d101.49597';
      expectCoords(parsePlaceInput(url), 12.630449, 101.49597, kind: PlaceInputKind.mapsLink);
    });

    test('q= latitude,longitude', () {
      expectCoords(
        parsePlaceInput('https://maps.google.com/?q=13.520786,99.963528'),
        13.520786,
        99.963528,
        kind: PlaceInputKind.mapsLink,
      );
    });

    test('query= parameter', () {
      expectCoords(
        parsePlaceInput('https://www.google.com/maps/search/?api=1&query=13.7563,100.5018'),
        13.7563,
        100.5018,
      );
    });

    test('ll= parameter', () {
      expectCoords(
        parsePlaceInput('https://maps.google.com/?ll=13.520786,99.963528'),
        13.520786,
        99.963528,
      );
    });

    test('destination= and center= parameters', () {
      expectCoords(
        parsePlaceInput(
          'https://www.google.com/maps/dir/?api=1&destination=12.630449,101.49597',
        ),
        12.630449,
        101.49597,
      );
      expectCoords(
        parsePlaceInput('https://www.google.com/maps/@?api=1&map_action=map&center=13.75,100.5'),
        13.75,
        100.5,
      );
    });

    test('/place/lat,lng path', () {
      expectCoords(
        parsePlaceInput('https://www.google.com/maps/place/12.630449,101.49597'),
        12.630449,
        101.49597,
      );
    });

    test('/@lat,lng,zoom when no !3d!4d pin is present', () {
      expectCoords(
        parsePlaceInput('https://www.google.com/maps/@13.520786,99.963528,17z'),
        13.520786,
        99.963528,
      );
    });

    test('URL-encoded comma in q=', () {
      expectCoords(
        parsePlaceInput('https://maps.google.com/?q=13.520786%2C99.963528'),
        13.520786,
        99.963528,
      );
    });

    test('link without scheme is still recognized', () {
      expectCoords(
        parsePlaceInput('maps.google.com/?q=13.520786,99.963528'),
        13.520786,
        99.963528,
        kind: PlaceInputKind.mapsLink,
      );
    });

    test('share-sheet paste with title plus URL', () {
      const paste = 'Bari Lamai Resort\nhttps://maps.google.com/?q=12.630449,101.49597';
      expectCoords(parsePlaceInput(paste), 12.630449, 101.49597, kind: PlaceInputKind.mapsLink);
    });

    test('full maps URL without coordinates is mapsLink missing coords', () {
      final input = parsePlaceInput('https://www.google.com/maps/place/Bari+Lamai+Resort/');
      expect(input.kind, PlaceInputKind.mapsLink);
      expect(input.coords, isNull);
      expect(input.isMapsLinkMissingCoords, isTrue);
    });

    test('short maps.app.goo.gl link needs redirect', () {
      final input = parsePlaceInput('https://maps.app.goo.gl/abc123');
      expect(input.kind, PlaceInputKind.shortMapsLink);
      expect(input.needsRedirect, isTrue);
      expect(input.coords, isNull);
      expect(input.url, 'https://maps.app.goo.gl/abc123');
    });

    test('short goo.gl/maps link needs redirect', () {
      final input = parsePlaceInput('https://goo.gl/maps/abc123');
      expect(input.kind, PlaceInputKind.shortMapsLink);
      expect(input.needsRedirect, isTrue);
    });
  });

  group('fall-through to name search', () {
    test('invalid text falls through to normal name search', () {
      for (final text in [
        'บารีละไมรีสอร์ท',
        'Bari Lamai Resort',
        'กรุงเทพ',
        'hello world',
        'Sukhumvit 11, Bangkok',
        'not a url or coord',
      ]) {
        final input = parsePlaceInput(text);
        expect(input.kind, PlaceInputKind.name, reason: text);
        expect(input.coords, isNull, reason: text);
      }
    });

    test('empty and whitespace are name', () {
      expect(parsePlaceInput('').kind, PlaceInputKind.name);
      expect(parsePlaceInput('   ').kind, PlaceInputKind.name);
    });
  });

  group('formatCoordLabel', () {
    test('uses up to 5 decimal places', () {
      expect(formatCoordLabel(12.630449, 101.49597), 'พิกัด 12.63045, 101.49597');
    });
  });
}
