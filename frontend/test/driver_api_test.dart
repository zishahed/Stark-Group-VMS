import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'driver registry and assignment calls use their REST endpoints',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/v1/drivers') {
          return http.Response(
            jsonEncode([
              {
                'id': 'driver-id',
                'fullName': 'Karim Rahman',
                'phoneNumber': '+8801700000000',
                'email': null,
                'licenseNumber': 'DRV-001',
                'licenseType': 'Professional',
                'licenseExpiryDate': '2027-12-01',
                'joiningDate': '2025-01-01',
                'assignedDepot': 'Central depot',
                'driverStatus': 'ACTIVE',
                'notes': '',
                'available': true,
                'currentAssignmentId': null,
                'currentVehicleId': null,
                'currentVehicleName': null,
                'currentVehicleNumberPlate': null,
                'createdAt': '2026-01-01T00:00:00Z',
                'updatedAt': '2026-01-01T00:00:00Z',
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        final assignment = {
          'id': 'assignment-id',
          'vehicleId': 'vehicle-id',
          'vehicleName': 'Toyota Corolla',
          'vehicleNumberPlate': 'DHAKA-METRO-CHA-11-1234',
          'driverId': 'driver-id',
          'driverName': 'Karim Rahman',
          'licenseNumber': 'DRV-001',
          'assignedAt': '2026-12-04T10:00:00Z',
          'endedAt': request.method == 'PATCH' ? '2026-12-04T11:00:00Z' : null,
          'assignedBy': 'owner-id',
          'notes': 'Morning route',
          'endReason': request.method == 'PATCH' ? 'Route changed' : null,
        };
        return http.Response(
          jsonEncode(assignment),
          request.method == 'POST' ? 201 : 200,
          headers: {'content-type': 'application/json'},
        );
      });
      final api = ApiClient(httpClient: client);
      addTearDown(api.close);

      final drivers = await api.listDrivers();
      final createdAssignment = await api.assignDriver(
        vehicleId: 'vehicle-id',
        driverId: 'driver-id',
        notes: 'Morning route',
      );
      final endedAssignment = await api.endDriverAssignment(
        assignmentId: createdAssignment.id,
        endReason: 'Route changed',
      );

      expect(drivers.single.fullName, 'Karim Rahman');
      expect(drivers.single.available, isTrue);
      expect(createdAssignment.vehicleId, 'vehicle-id');
      expect(endedAssignment.endedAt, isNotNull);
      expect(requests.map((request) => request.url.path), [
        '/api/v1/drivers',
        '/api/v1/vehicles/vehicle-id/assignments',
        '/api/v1/assignments/assignment-id/end',
      ]);
      expect(jsonDecode(requests[1].body), {
        'driverId': 'driver-id',
        'notes': 'Morning route',
      });
      expect(jsonDecode(requests[2].body), {
        'endReason': 'Route changed',
        'notes': '',
      });
    },
  );
}
