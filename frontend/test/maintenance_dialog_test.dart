import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/api.dart';
import 'package:frontend/maintenance.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('maintenance record dialog uses the registry form layout', (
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
        return http.Response('', 404);
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MaintenanceModuleScreen(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Add record'));
    await tester.pumpAndSettle();

    expect(find.text('Record a service or maintenance event'), findsOneWidget);
    expect(find.text('MAINTENANCE RECORD'), findsOneWidget);
    expect(find.text('Vehicle *', findRichText: true), findsOneWidget);
    expect(find.text('Maintenance type *', findRichText: true), findsOneWidget);
    expect(find.text('Service date *', findRichText: true), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Add record'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
