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

  test('vehicle status changes use the dedicated PATCH endpoint', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response(
        jsonEncode({
          'id': 'vehicle-id',
          'vehicleName': 'Fleet van',
          'manufacturer': 'Toyota',
          'model': 'Hiace',
          'color': 'White',
          'numberPlate': 'DHAKA-METRO-CHA-11-1234',
          'vehicleType': 'VAN',
          'fuelType': 'DIESEL',
          'status': 'INACTIVE',
          'assignedDepot': 'Central depot',
          'notes': '',
          'seatCapacity': 12,
          'engineCc': 2800,
          'manufactureYear': 2024,
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(httpClient: client);
    addTearDown(api.close);

    final vehicle = await api.changeVehicleStatus('vehicle-id', 'INACTIVE');

    expect(requests, hasLength(1));
    expect(requests.single.method, 'PATCH');
    expect(requests.single.url.path, '/api/v1/vehicles/vehicle-id/status');
    final body = jsonDecode(requests.single.body) as Map<String, dynamic>;
    expect(body['status'], 'INACTIVE');
    expect(vehicle.status, 'INACTIVE');
  });

  test(
    'vehicle listing sends filters, sorting, and pagination parameters',
    () async {
      late http.Request request;
      final api = ApiClient(
        httpClient: MockClient((incoming) async {
          request = incoming;
          return http.Response(
            jsonEncode({
              'items': [],
              'total': 0,
              'page': 0,
              'size': 10,
              'totalPages': 0,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(api.close);

      await api.listVehicles(
        page: 0,
        size: 10,
        search: 'toyota',
        status: 'ACTIVE',
        vehicleType: 'SUV',
        fuelType: 'DIESEL',
        assignmentStatus: 'ASSIGNED',
        sortBy: 'numberPlate',
        direction: 'asc',
      );

      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/vehicles');
      expect(request.url.queryParameters, {
        'page': '0',
        'size': '10',
        'search': 'toyota',
        'status': 'ACTIVE',
        'vehicleType': 'SUV',
        'fuelType': 'DIESEL',
        'assignmentStatus': 'ASSIGNED',
        'sortBy': 'numberPlate',
        'direction': 'asc',
      });
    },
  );
}
