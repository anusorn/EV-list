#!/usr/bin/env python3
"""Unit tests for the station build rules (dedupe and the publish guard)."""
import unittest

from build_stations import (
    MIN_FRACTION,
    build_records,
    charger_type,
    dedupe_evat,
    validate_records,
)


def evat(operator, number, lat, lng, name='station', status='active'):
    return {
        'id': f'{operator}_{number}',
        'name': name,
        'address': 'addr',
        'town': 'town',
        'province': 'กรุงเทพมหานคร',
        'lat': lat,
        'lng': lng,
        'operator': operator,
        'num_points': 2,
        'status': status,
        'connections': [{'connector_type': 'DC_CCS2', 'quantity': 2, 'power_kw': None}],
    }


def padded(count, previous):
    """Build `count` synthetic records and validate them against `previous`."""
    rows = [evat('pea', i, 13 + i * 0.01, 100) for i in range(count)]
    records = build_records(rows, [])
    return validate_records(records, previous)


class DedupeTest(unittest.TestCase):
    def test_same_operator_and_rounded_coordinate_drops_the_later_row(self):
        rows = [
            evat('pea', 1, 13.123456, 100.123456, name='first'),
            evat('pea', 2, 13.123457, 100.123456, name='second'),
        ]
        kept = dedupe_evat(rows)
        self.assertEqual([row['id'] for row in kept], ['pea_1'])

    def test_different_operators_at_the_same_coordinate_are_kept(self):
        rows = [
            evat('pea', 1, 13.5, 100.5),
            evat('spark', 2, 13.5, 100.5),
        ]
        kept = dedupe_evat(rows)
        self.assertEqual(len(kept), 2)

    def test_inactive_status_is_not_published(self):
        rows = [evat('pea', 1, 13.5, 100.5, status='inactive')]
        self.assertEqual(dedupe_evat(rows), [])


class TypeTest(unittest.TestCase):
    def test_connector_mix(self):
        self.assertEqual(charger_type(''), 'unknown')
        self.assertEqual(charger_type('AC_TYPE2x2'), 'ac')
        self.assertEqual(charger_type('DC_CCS2x2'), 'dc')
        self.assertEqual(charger_type('AC_TYPE2x1; DC_CCS2x1'), 'both')
        self.assertEqual(charger_type('Tesla/CCS2 stalls @250kW'), 'dc')


class PublishGuardTest(unittest.TestCase):
    def test_rejects_a_drop_below_eighty_percent(self):
        # Minimum count is 1000, so use a previous count large enough that
        # 80% is the binding constraint.
        error = padded(1200, previous=2000)
        self.assertIsNotNone(error)
        self.assertIn('80%', error)

    def test_accepts_a_count_at_the_eighty_percent_boundary(self):
        previous = 2000
        count = int(previous * MIN_FRACTION)
        self.assertIsNone(padded(count, previous=previous))

    def test_rejects_a_count_under_the_absolute_minimum(self):
        error = padded(50, previous=None)
        self.assertIsNotNone(error)
        self.assertIn('minimum', error)

    def test_rejects_a_sudden_spike(self):
        error = padded(2500, previous=1000)
        self.assertIsNotNone(error)
        self.assertIn('refusing', error)

    def test_tesla_country_filter(self):
        sites = [
            {
                'id': 1,
                'name': 'Bangkok',
                'status': 'OPEN',
                'address': {'street': '1', 'city': 'Bangkok', 'state': 'Bangkok', 'country': 'Thailand'},
                'gps': {'latitude': 13.7, 'longitude': 100.5},
                'stallCount': 4,
                'powerKilowatt': 250,
            },
            {
                'id': 2,
                'name': 'Ashburn',
                'status': 'OPEN',
                'address': {'street': '1', 'city': 'Ashburn', 'state': 'VA', 'country': 'USA'},
                'gps': {'latitude': 39.0, 'longitude': -77.5},
                'stallCount': 8,
                'powerKilowatt': 250,
            },
        ]
        # One EVAT row is not enough to pass the minimum count; call the
        # converter directly and inspect brands instead of the publish guard.
        records = build_records([evat('pea', 1, 13.1, 100.1)], sites)
        brands = [rec['brand'] for rec in records]
        self.assertEqual(brands, ['PEA VOLTA', 'Tesla Supercharger'])
        self.assertEqual(records[1]['id'], 'tesla_1')
        self.assertEqual(records[1]['connectors'], 'Tesla/CCS2 stalls @250kW')


if __name__ == '__main__':
    unittest.main()
