import 'package:flutter_test/flutter_test.dart';
import 'package:noor/services/radio_catalog_service.dart';

void main() {
  group('RadioStation data saver', () {
    RadioStation station({String? low, int lowKbps = 0}) => RadioStation(
          id: 's',
          nameAr: 'إذاعة',
          descriptionAr: '',
          url: 'https://example.com/full',
          featured: false,
          bitrateKbps: 128,
          lowBitrateUrl: low,
          lowBitrateKbps: lowKbps,
        );

    test('parses bitrate and low-bitrate fields', () {
      final s = RadioStation.fromJson(const {
        'id': 's',
        'nameAr': 'إذاعة',
        'url': 'https://example.com/full',
        'bitrateKbps': 128,
        'lowBitrateUrl': 'https://example.com/low',
        'lowBitrateKbps': 32,
      });
      expect(s.bitrateKbps, 128);
      expect(s.hasLowBitrate, isTrue);
      expect(s.urlFor(dataSaver: true), 'https://example.com/low');
      expect(s.bitrateFor(dataSaver: true), 32);
    });

    test('uses full stream when data saver is off', () {
      final s = station(low: 'https://example.com/low', lowKbps: 32);
      expect(s.urlFor(dataSaver: false), 'https://example.com/full');
      expect(s.bitrateFor(dataSaver: false), 128);
    });

    test('rejects insecure low-bitrate URLs', () {
      final s = RadioStation.fromJson(const {
        'id': 's',
        'nameAr': 'إذاعة',
        'url': 'https://example.com/full',
        'bitrateKbps': 128,
        'lowBitrateUrl': 'http://example.com/low',
        'lowBitrateKbps': 32,
      });
      expect(s.hasLowBitrate, isFalse);
      expect(s.urlFor(dataSaver: true), 'https://example.com/full');
      expect(s.bitrateFor(dataSaver: true), 128);
    });

    test('falls back to primary bitrate when low bitrate is unknown', () {
      final s = station(low: 'https://example.com/low');
      expect(s.bitrateFor(dataSaver: true), 128);
    });
  });

  group('estimated data usage', () {
    test('128 kbps for one minute is about 960 KB', () {
      expect(
        estimatedDataBytes(
          bitrateKbps: 128,
          elapsed: const Duration(minutes: 1),
        ),
        closeTo(960000, 0.1),
      );
    });

    test('formats megabytes for long sessions', () {
      expect(
        formatEstimatedData(
          bitrateKbps: 128,
          elapsed: const Duration(minutes: 10),
        ),
        '9.2 م.ب',
      );
    });

    test('zero bitrate or elapsed time yields zero', () {
      expect(
        estimatedDataBytes(bitrateKbps: 0, elapsed: const Duration(minutes: 1)),
        0,
      );
      expect(
        estimatedDataBytes(bitrateKbps: 128, elapsed: Duration.zero),
        0,
      );
      expect(formatEstimatedData(bitrateKbps: 128, elapsed: Duration.zero), '0 بايت');
    });
  });
}
