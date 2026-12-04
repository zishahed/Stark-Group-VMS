import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:frontend/api.dart';
import 'package:frontend/dashboard_screen.dart';

void main() {
  testWidgets('auto-applies the selected status after 350 milliseconds', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final requests = <http.Request>[];
    final api = ApiClient(
      httpClient: MockClient((request) async {
        requests.add(request);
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
              'size': 9,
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

    expect(find.text('Apply filters'), findsNothing);
    expect(find.text('Vehicle type'), findsNothing);
    expect(find.text('Fuel type'), findsNothing);
    expect(find.text('OPERATIONAL STATUS'), findsNothing);
    expect(find.text('SORTING'), findsNothing);
    expect(find.byTooltip('Reset filters'), findsOneWidget);

    final inactiveOption = find.text('Inactive').last;
    await tester.ensureVisible(inactiveOption);
    await tester.pumpAndSettle();
    await tester.tap(inactiveOption);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 349));

    expect(
      requests.where(
        (request) => request.url.queryParameters['status'] == 'INACTIVE',
      ),
      isEmpty,
    );

    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();

    expect(
      requests.where(
        (request) => request.url.queryParameters['status'] == 'INACTIVE',
      ),
      isNotEmpty,
    );
  });
}
