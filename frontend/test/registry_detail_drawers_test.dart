import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/api.dart';
import 'package:frontend/dashboard_screen.dart';
import 'package:frontend/drivers.dart';
import 'package:frontend/maintenance.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('driver status filters are selectable tiles', (tester) async {
    var filters = const DriverRegistryFilters();
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: DriverRegistryFilterPanel(
              filters: filters,
              onChanged: (value) => setState(() => filters = value),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Inactive'));
    await tester.pumpAndSettle();

    expect(filters.status, 'INACTIVE');
  });

  testWidgets('maintenance status filters are selectable tiles', (
    tester,
  ) async {
    var filters = const MaintenanceRegistryFilters();
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: MaintenanceRegistryFilterPanel(
              filters: filters,
              onChanged: (value) => setState(() => filters = value),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('In progress'));
    await tester.pumpAndSettle();

    expect(filters.status, 'IN_PROGRESS');
  });

  testWidgets('vehicle drawer shows the assigned driver profile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = ApiClient(
      httpClient: MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/vehicles/summary') {
          return http.Response(
            jsonEncode({
              'total': 1,
              'active': 1,
              'available': 0,
              'assigned': 1,
              'maintenance': 0,
              'inactive': 0,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (path == '/api/v1/notifications' ||
            path == '/api/v1/vehicles/vehicle-id/documents' ||
            path == '/api/v1/vehicles/vehicle-id/maintenance') {
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (path == '/api/v1/vehicles') {
          return http.Response(
            jsonEncode({
              'items': [_vehicleJson()],
              'total': 1,
              'page': 0,
              'size': 9,
              'totalPages': 1,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (path == '/api/v1/vehicles/vehicle-id/assignments/current') {
          return http.Response(
            jsonEncode({
              'id': 'assignment-id',
              'vehicleId': 'vehicle-id',
              'vehicleName': 'Executive SUV 01',
              'vehicleNumberPlate': 'DHAKA-METRO-GHA-12-3456',
              'driverId': 'driver-id',
              'driverName': 'Karim Rahman',
              'licenseNumber': 'DL-001',
              'assignedAt': '2026-12-01T10:00:00Z',
              'endedAt': null,
              'assignedBy': 'owner-id',
              'notes': 'Morning route',
              'endReason': null,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (path == '/api/v1/drivers/driver-id') {
          return http.Response(
            jsonEncode(_driverJson()),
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
          session: const AuthSession('token', 'Test User', 'test@example.com'),
          onLogout: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Executive SUV 01').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Driver'));
    await tester.pumpAndSettle();

    expect(find.text('Karim Rahman'), findsOneWidget);
    expect(find.text('+8801700000000'), findsOneWidget);
    await tester.drag(find.text('Driver information'), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Morning route'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('driver registry opens a styled profile detail pane', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = ApiClient(
      httpClient: MockClient((request) async {
        if (request.url.path == '/api/v1/drivers') {
          return http.Response(
            jsonEncode([
              _driverJson(),
              {
                ..._driverJson(),
                'id': 'arif-driver',
                'fullName': 'Arif Hasan',
                'licenseNumber': 'DL-002',
              },
              {
                ..._driverJson(),
                'id': 'leave-driver',
                'fullName': 'Mahmud Islam',
                'driverStatus': 'ON_LEAVE',
                'currentAssignmentId': null,
                'currentVehicleId': null,
                'currentVehicleName': null,
                'currentVehicleNumberPlate': null,
                'available': true,
              },
            ]),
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
        return http.Response('', 404);
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DriversRegistryScreen(
            api: api,
            onChanged: () async {},
            filters: const DriverRegistryFilters(status: 'ACTIVE'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('driver-card-leave-driver')),
      findsNothing,
    );
    expect(
      tester
          .getTopLeft(find.byKey(const ValueKey('driver-card-arif-driver')))
          .dx,
      lessThan(
        tester
            .getTopLeft(find.byKey(const ValueKey('driver-card-driver-id')))
            .dx,
      ),
    );
    final driverCard = find.byKey(const ValueKey('driver-card-driver-id'));
    final driverCardColor =
        (tester.widget<AnimatedContainer>(driverCard).decoration
                as BoxDecoration)
            .color;
    final driverMouse = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
    );
    await driverMouse.addPointer(location: Offset.zero);
    await driverMouse.moveTo(tester.getCenter(driverCard));
    await tester.pump(const Duration(milliseconds: 250));
    final hoveredDriverCardColor =
        (tester.widget<AnimatedContainer>(driverCard).decoration
                as BoxDecoration)
            .color;
    expect(hoveredDriverCardColor, isNot(driverCardColor));
    await tester.tap(find.text('Karim Rahman').first);
    await tester.pumpAndSettle();

    expect(find.text('Driver details'), findsOneWidget);
    expect(find.text('Contact information'), findsOneWidget);
    expect(find.text('+8801700000000'), findsOneWidget);
    expect(find.text('Licence & service'), findsOneWidget);
    await tester.drag(find.text('Licence & service'), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('ASSIGNED VEHICLE'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('maintenance registry opens a styled record detail pane', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = ApiClient(
      httpClient: MockClient((request) async {
        if (request.url.path == '/api/v1/maintenance') {
          return http.Response(
            jsonEncode([
              _maintenanceJson(),
              {
                ..._maintenanceJson(),
                'id': 'older-maintenance',
                'serviceDate': '2026-11-01',
              },
              {
                ..._maintenanceJson(),
                'id': 'completed-maintenance',
                'maintenanceStatus': 'COMPLETED',
                'maintenanceType': 'BRAKE_SERVICE',
              },
            ]),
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
        return http.Response('', 404);
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MaintenanceModuleScreen(
            api: api,
            filters: const MaintenanceRegistryFilters(
              status: 'SCHEDULED',
              type: 'OIL_CHANGE',
              sortBy: 'serviceDate',
              direction: 'asc',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('maintenance-card-completed-maintenance')),
      findsNothing,
    );
    expect(
      tester
          .getTopLeft(
            find.byKey(const ValueKey('maintenance-card-older-maintenance')),
          )
          .dy,
      lessThan(
        tester
            .getTopLeft(
              find.byKey(const ValueKey('maintenance-card-maintenance-id')),
            )
            .dy,
      ),
    );
    final maintenanceCard = find.byKey(
      const ValueKey('maintenance-card-maintenance-id'),
    );
    final maintenanceCardColor =
        (tester.widget<AnimatedContainer>(maintenanceCard).decoration
                as BoxDecoration)
            .color;
    final maintenanceMouse = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
    );
    await maintenanceMouse.addPointer(location: Offset.zero);
    await maintenanceMouse.moveTo(tester.getCenter(maintenanceCard));
    await tester.pump(const Duration(milliseconds: 250));
    final hoveredMaintenanceCardColor =
        (tester.widget<AnimatedContainer>(maintenanceCard).decoration
                as BoxDecoration)
            .color;
    expect(hoveredMaintenanceCardColor, isNot(maintenanceCardColor));
    await tester.tap(find.text('Oil change').first);
    await tester.pumpAndSettle();

    expect(find.text('Maintenance details'), findsOneWidget);
    expect(find.text('Service information'), findsOneWidget);
    expect(find.text('Metro Auto Care'), findsOneWidget);
    expect(find.text('DHAKA-METRO-GHA-12-3456'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Map<String, dynamic> _driverJson() => {
  'id': 'driver-id',
  'fullName': 'Karim Rahman',
  'phoneNumber': '+8801700000000',
  'email': 'karim@example.com',
  'licenseNumber': 'DL-001',
  'licenseType': 'Professional',
  'licenseExpiryDate': '2027-12-01',
  'joiningDate': '2025-01-01',
  'assignedDepot': 'Central depot',
  'driverStatus': 'ACTIVE',
  'notes': 'Experienced city driver',
  'available': false,
  'currentAssignmentId': 'assignment-id',
  'currentVehicleId': 'vehicle-id',
  'currentVehicleName': 'Toyota Corolla',
  'currentVehicleNumberPlate': 'DHAKA-METRO-GHA-12-3456',
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
};

Map<String, dynamic> _vehicleJson() => {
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
};

Map<String, dynamic> _maintenanceJson() => {
  'id': 'maintenance-id',
  'vehicleId': 'vehicle-id',
  'vehicleName': 'Executive SUV 01',
  'numberPlate': 'DHAKA-METRO-GHA-12-3456',
  'maintenanceType': 'OIL_CHANGE',
  'serviceDate': '2026-12-01',
  'completedDate': null,
  'cost': '4500.00',
  'workshop': 'Metro Auto Care',
  'odometerKm': 45000,
  'maintenanceStatus': 'SCHEDULED',
  'nextServiceDate': '2027-03-01',
  'notes': 'Replace oil filter',
  'createdAt': '2026-12-01T00:00:00Z',
  'updatedAt': '2026-12-01T00:00:00Z',
};
