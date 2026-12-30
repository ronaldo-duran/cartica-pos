import 'dart:convert';
import 'dart:io';

import 'package:cartica_pos/src/data/api/api_client.dart';
import 'package:cartica_pos/src/data/api/models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/data/secure/token_store.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/session/providers.dart';
import 'package:cartica_pos/src/features/updates/update_service.dart';
import 'package:cartica_pos/src/ui/home_screen.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../features/update_service_test.dart' show FakeInstaller, versionJson;
import '../helpers.dart';
import 'shift_flow_test.dart' show settle;

/// Avisar y actualizar sin perder nada (spec 009).
void main() {
  late AppDatabase db;
  late FakeCloud cloud;
  late FakeInstaller installer;
  late Directory dir;

  const info = RegisterInfo(
    merchantName: 'Fritos',
    registerName: 'Caja 1',
    prefix: 'C1',
  );
  const owner = Staff(id: 'S0', name: 'Ana', role: 'owner', pinHash: '');
  final good = sha256.convert(utf8.encode('APK')).toString();

  setUp(() async {
    db = memoryDatabase();
    cloud = FakeCloud()
      ..routes['/descargar/android/0.4.0'] = (_) => http.Response('APK', 200);
    installer = FakeInstaller();
    dir = await Directory.systemTemp.createTemp('upd');
    await LocalStore(db).saveBootstrap(
      BootstrapDto.fromJson(bootstrapJson()),
      now: DateTime.utc(2026),
    );
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  Future<void> known(Map<String, Object?> json) => db.writeSetting(
    UpdateService.key,
    jsonEncode({...json, 'checked_at': '2026-12-11T12:00:00Z'}),
  );

  Future<void> show(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2200);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
          httpClientProvider.overrideWithValue(cloud.client),
          updateServiceProvider.overrideWithValue(
            UpdateService(
              api: ApiClient(
                baseUrl: 'https://pos.test',
                httpClient: cloud.client,
              ),
              tokens: MemoryTokenStore(),
              db: db,
              current: '0.3.0',
              client: cloud.client,
              downloads: () async => dir,
              installer: installer,
            ),
          ),
        ],
        child: const MaterialApp(
          home: HomeScreen(staff: owner, info: info),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Key key) async {
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(key));
    await settle(tester);
  }

  testWidgets('sin version nueva no hay aviso', (tester) async {
    await known(versionJson(latest: null));
    await show(tester);
    expect(find.byKey(const Key('update-banner')), findsNothing);
  });

  testWidgets('ofrece la nueva y espera a que cierre el turno (RF-009-06)', (
    tester,
  ) async {
    await known(versionJson(sha: good));
    await show(tester);
    expect(find.text('Hay una versión nueva: 0.4.0.'), findsOneWidget);
    expect(find.text('Reportes'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('opening-cash')), '0');
    await tap(tester, const Key('open-shift'));
    expect(find.byKey(const Key('update-after-shift')), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('update-now')),
    );
    expect(button.onPressed, isNull);
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('new-order'))).onPressed,
      isNotNull,
    );
  });

  testWidgets('sin turno abierto instala con un toque', (tester) async {
    await known(versionJson(sha: good));
    await show(tester);
    await tap(tester, const Key('update-now'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await settle(tester);
    expect(installer.content, 'APK');
  });

  testWidgets('version vieja: no abre pedidos y no pierde nada (CA-009-02)', (
    tester,
  ) async {
    await known(versionJson(min: '0.3.5', sha: 'f' * 64));
    await show(tester);
    await tester.enterText(find.byKey(const Key('opening-cash')), '0');
    await tap(tester, const Key('open-shift'));

    expect(find.textContaining('ya no es compatible'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('new-order'))).onPressed,
      isNull,
    );

    // Obligatoria: se puede actualizar con el turno abierto.
    await tap(tester, const Key('update-now'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await settle(tester);
    expect(find.byKey(const Key('update-error')), findsOneWidget);
    expect(installer.installed, isNull);
    final pending = await tester.runAsync(() => db.select(db.outbox).get());
    expect(pending, isNotEmpty);
  });
}
