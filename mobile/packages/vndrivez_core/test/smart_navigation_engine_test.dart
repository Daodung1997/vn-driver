import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:vndrivez_core/vndrivez_core.dart';

void main() {
  group('SmartNavigationEngine sequential multi-stop & off-route tests', () {
    test('extractOrderedWaypoints enforces strict sequential target order (1 -> 2 -> B)', () async {
      final trip = {
        'pickup_address': 'Vinhomes Metropolis, 29 Liễu Giai',
        'pickup_lat': 21.0320,
        'pickup_lng': 105.8143,
        'dropoff_address': 'Nhà máy Canon Bắc Thăng Long',
        'dropoff_lat': 21.1235,
        'dropoff_lng': 105.7768,
        'itinerary_stops': [
          {
            'seq': 1,
            'location': 'Khu Đoàn Ngoại Giao',
            'lat': 21.0652,
            'lng': 105.7992,
            'completed': true,
          },
          {
            'seq': 2,
            'location': 'Lotte Mall West Lake',
            'lat': 21.0760,
            'lng': 105.8123,
            'completed': false,
          },
          {
            'seq': 3,
            'location': 'Cầu Nhật Tân',
            'lat': 21.0940,
            'lng': 105.8215,
            'completed': false,
          },
        ],
      };

      final wps = await SmartNavigationEngine.extractOrderedWaypoints(trip);
      expect(wps.length, 5); // A, 1, 2, 3, B
      expect(wps[0].badge, 'A');
      expect(wps[1].badge, '1');
      expect(wps[1].completed, isTrue);
      expect(wps[1].isCurrentTarget, isFalse);

      // Stop #2 must be the active current target (cannot jump to #3 or B!)
      expect(wps[2].badge, '2');
      expect(wps[2].isCurrentTarget, isTrue);
      expect(wps[3].badge, '3');
      expect(wps[3].isCurrentTarget, isFalse);
      expect(wps[4].badge, 'B');
      expect(wps[4].isCurrentTarget, isFalse);
    });

    test('evaluateOffRoute returns on-route when vehicle is within 75m of road polyline', () async {
      const route = RankedRouteOption(
        priorityRank: 1,
        points: [
          LatLng(21.0320, 105.8143),
          LatLng(21.0500, 105.8130),
          LatLng(21.0760, 105.8123),
        ],
        distanceKm: 5.2,
        baseDurationMin: 11,
        adjustedDurationMin: 11,
        priorityScore: 11,
        mainCorridors: ['Võ Chí Công'],
        steps: [
          TurnStepInstruction(
            maneuverType: 'turn',
            modifier: 'right',
            streetName: 'Võ Chí Công',
            distanceMeters: 350,
            location: LatLng(21.0500, 105.8130),
          ),
        ],
        encounteredHazards: [],
        hasFlooding: false,
        hasTrafficJam: false,
        hasNarrowRoad: false,
        avoidsHazardsOnAlternatives: true,
      );

      final onRoad = await SmartNavigationEngine.evaluateOffRoute(
        vehiclePos: const LatLng(21.0410, 105.8136),
        activeRoute: route,
      );
      expect(onRoad.isOffRoute, isFalse);
      expect(onRoad.crossTrackMeters, lessThan(40));
      expect(onRoad.activeNextStep?.formatInstruction('vi'), contains('Võ Chí Công'));
      expect(route.priorityTitle('vi'), contains('Ưu tiên 1'));
      expect(route.conditionSummary('ja'), contains('冠水/渋滞を回避'));
    });
  });
}
