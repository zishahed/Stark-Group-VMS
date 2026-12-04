import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:frontend/api.dart';

void main() {
  test('maintenance completion sends a PATCH request', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response(
        jsonEncode({
          'id': 'record-id',
          'vehicleId': 'vehicle-id',
          'vehicleName': 'Fleet van',
          'numberPlate': 'DHAKA-METRO-CHA-11-1234',
          'maintenanceType': 'ROUTINE_SERVICE',
          'serviceDate': '2026-12-01',
          'completedDate': '2026-12-04',
          'cost': 1250.50,
          'workshop': 'Central workshop',
          'odometerKm': 45000,
          'maintenanceStatus': 'COMPLETED',
          'nextServiceDate': null,
          'notes': '',
          'createdAt': null,
          'updatedAt': null,
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(httpClient: client);
    addTearDown(api.close);

    final record = await api.changeMaintenanceStatus(
      recordId: 'record-id',
      maintenanceStatus: MaintenanceStatus.completed,
      completedDate: DateTime(2026, 12, 4),
      cost: '1250.50',
    );

    expect(requests, hasLength(1));
    expect(requests.single.method, 'PATCH');
    expect(requests.single.url.path, '/api/v1/maintenance/record-id/status');
    final body = jsonDecode(requests.single.body) as Map<String, dynamic>;
    expect(body['maintenanceStatus'], 'COMPLETED');
    expect(body['completedDate'], '2026-12-04');
    expect(record.maintenanceStatus, MaintenanceStatus.completed);
  });
}
