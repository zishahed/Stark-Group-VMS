import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/api.dart';
import 'package:frontend/dashboard_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Drivers action opens the driver registry', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = ApiClient(
      httpClient: MockClient((request) async {
        if (request.url.path == '/api/v1/vehicles/summary') {
          return http.Response(
            jsonEncode({
              'total': 0,
              'active': 0,
              'available': 0,
              'assigned': 0,
              'maintenance': 0,
              'inactive': 0,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/v1/notifications') {
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/v1/vehicles') {
          return http.Response(
            jsonEncode({
              'items': [],
              'total': 0,
              'page': 0,
              'size': 50,
              'totalPages': 0,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/v1/drivers') {
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/v1/maintenance') {
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/v1/dashboard/summary') {
          return http.Response(
            jsonEncode({
              'vehicles': {
                'total': 4,
                'active': 2,
                'maintenance': 1,
                'inactive': 1,
                'assigned': 2,
                'unassigned': 2,
              },
              'drivers': {
                'total': 3,
                'assigned': 2,
                'available': 1,
                'onLeave': 0,
              },
              'documents': {
                'total': 6,
                'valid': 2,
                'expiringSoon': 1,
                'expired': 1,
                'notApplicable': 2,
              },
              'maintenance': {
                'inProgress': 1,
                'completedThisMonth': 2,
                'scheduled': 1,
                'monthlyCost': 86500.00,
                'currency': 'BDT',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('', 404);
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: FleetDashboardScreen(
          api: api,
          session: const AuthSession(
            'test-token',
            'Test User',
            'test@example.com',
          ),
          onLogout: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Drivers'));
    await tester.pumpAndSettle();

    expect(find.text('Drivers'), findsOneWidget);
    expect(find.text('Driver filters'), findsOneWidget);
    expect(find.text('No drivers registered yet.'), findsOneWidget);
    expect(find.text('Add driver'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Add driver'));
    await tester.pumpAndSettle();

    expect(
      find.text('Create a new driver record for your fleet'),
      findsOneWidget,
    );
    expect(find.text('DRIVER INFORMATION'), findsOneWidget);
    expect(find.text('Full name *', findRichText: true), findsOneWidget);
    expect(
      find.text('Licence expiry date *', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Save driver'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Maintenance'));
    await tester.pumpAndSettle();
    expect(find.text('Maintenance filters'), findsOneWidget);
    await tester.tap(find.byTooltip('Dashboard'));
    await tester.pumpAndSettle();

    expect(find.text('Fleet dashboard'), findsOneWidget);
    expect(find.text('No expiry tracking'), findsOneWidget);
    expect(find.text('BDT 86,500'), findsOneWidget);
    final vehiclesPosition = tester.getTopLeft(find.text('Vehicles').last);
    final driversPosition = tester.getTopLeft(find.text('Drivers').last);
    final documentsPosition = tester.getTopLeft(find.text('Documents'));
    final maintenancePosition = tester.getTopLeft(
      find.text('Maintenance').last,
    );
    expect(vehiclesPosition.dx, lessThan(driversPosition.dx));
    expect(vehiclesPosition.dy, closeTo(driversPosition.dy, 1));
    expect(documentsPosition.dx, lessThan(maintenancePosition.dx));
    expect(documentsPosition.dy, greaterThan(vehiclesPosition.dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Assign driver dialog uses the shared registry form layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = ApiClient(
      httpClient: MockClient((request) async {
        if (request.url.path == '/api/v1/vehicles/summary') {
          return http.Response(
            jsonEncode({
              'total': 1,
              'active': 1,
              'available': 1,
              'assigned': 0,
              'maintenance': 0,
              'inactive': 0,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/v1/notifications') {
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/v1/vehicles') {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 'vehicle-id',
                  'vehicleName': 'Executive SUV 01',
                  'manufacturer': 'Toyota',
                  'model': 'Highlander',
                  'color': 'Black',
                  'numberPlate': 'DHAKA-METRO-GHA-12-3456',
                  'vehicleType': 'SUV',
                  'fuelType': 'PETROL',
                  'status': 'ACTIVE',
                  'assignedDepot': 'Dhaka',
                  'notes': '',
                  'seatCapacity': 5,
                  'engineCc': 2500,
                  'manufactureYear': 2024,
                },
              ],
              'total': 1,
              'page': 0,
              'size': 50,
              'totalPages': 1,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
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
                'assignedDepot': 'Dhaka',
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
        return http.Response('', 404);
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: FleetDashboardScreen(
          api: api,
          session: const AuthSession(
            'test-token',
            'Test User',
            'test@example.com',
          ),
          onLogout: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Drivers'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Assign driver'));
    await tester.pumpAndSettle();

    expect(find.text('Link an eligible driver to a vehicle'), findsOneWidget);
    expect(find.text('Select the vehicle and driver'), findsOneWidget);
    expect(find.text('Vehicle *', findRichText: true), findsOneWidget);
    expect(find.text('Eligible driver *', findRichText: true), findsOneWidget);
    expect(
      find.text('Assignment notes (optional)', findRichText: true),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Assign driver'),
          )
          .onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });
}
