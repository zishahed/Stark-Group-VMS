import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/api.dart';
import 'package:frontend/screens.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('login shows wrong credentials below the animation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = ApiClient(
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({'message': 'Invalid email or password'}),
          401,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: AuthScreen(api: api, onAuthenticated: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'user@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'password');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    final message = find.text('wrong credentials');
    expect(message, findsOneWidget);
    expect(
      tester.getTopLeft(message).dy,
      greaterThan(
        tester.getBottomLeft(find.byKey(const ValueKey('login-animation'))).dy,
      ),
    );
  });

  testWidgets('login shows the server connection message below the animation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = ApiClient(
      httpClient: MockClient(
        (_) async => throw const SocketException('offline'),
      ),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: AuthScreen(api: api, onAuthenticated: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'user@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'password');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Server is not recheable. Try again'), findsOneWidget);
  });

  testWidgets('registration offers a red link to sign in', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = ApiClient(
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({'message': 'Email is already registered'}),
          409,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: AuthScreen(api: api, onAuthenticated: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('New to VMS? Create an account'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Test User');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'user@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'password123');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();

    final signInLink = find.text('already a user? Please click here');
    expect(signInLink, findsOneWidget);
    expect(
      find.text('An account with this email already exists.'),
      findsOneWidget,
    );
    final button = tester.widget<FilledButton>(
      find.ancestor(of: signInLink, matching: find.byType(FilledButton)),
    );
    expect(button.style?.backgroundColor?.resolve({}), const Color(0xFFB3263E));

    await tester.tap(signInLink);
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });
}
