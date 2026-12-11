import 'dart:convert';
import 'dart:io';

import 'package:cartica_pos/src/data/api/api_client.dart';
import 'package:cartica_pos/src/data/api/models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/data/secure/token_store.dart';
import 'package:cartica_pos/src/features/updates/update_service.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../helpers.dart';

/// Instalador de mentira: anota el archivo que le llega.
class FakeInstaller implements AppInstaller {
  File? installed;
  String? content;

  @override
  Future<void> install(File file) async {
    installed = file;
    content = await file.readAsString();
  }
}

Map<String, Object?> versionJson({
  String min = '0.1.0',
  String? latest = '0.4.0',
  String sha = '',
}) => {
  'platform': 'android',
  'min_version': min,
  'latest': latest == null
      ? null
      : {
          'version': latest,
          'min_version': min,
          'url': 'https://pos.test/descargar/android/$latest',
          'sha256': sha,
          'size': 3,
          'notes': 'Reportes',
          'published_at': '2026-12-11T15:00:00Z',
        },
};

void main() {
  late AppDatabase db;
  late FakeCloud cloud;
  late FakeInstaller installer;
  late Directory dir;
  var now = DateTime.utc(2026, 12, 11, 12);

  UpdateService service({String current = '0.3.0'}) => UpdateService(
    api: ApiClient(baseUrl: 'https://pos.test', httpClient: cloud.client),
    tokens: MemoryTokenStore()..token = 'crt_x',
    db: db,
    current: current,
    client: cloud.client,
    downloads: () async => dir,
    installer: installer,
    clock: () => now,
  );

  setUp(() async {
    db = memoryDatabase();
    cloud = FakeCloud();
    installer = FakeInstaller();
    dir = await Directory.systemTemp.createTemp('upd');
    now = DateTime.utc(2026, 12, 11, 12);
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  test('contrato de la nube', () {
    final dto = AppVersionDto.fromJson(contractExample('app-version'));
    expect(dto.latest!.version, '0.4.0');
    expect(dto.latest!.size, greaterThan(0));
    expect(AppVersionDto.fromJson(versionJson(latest: null)).latest, isNull);
  });

  test('revisa al arrancar y luego cada 6 horas (RF-009-04)', () async {
    cloud.on('/api/v1/app-version', 200, versionJson());
    final updates = service();
    expect((await updates.status()).available, isFalse);

    await updates.checkIfDue();
    await updates.checkIfDue();
    expect(cloud.requests, hasLength(1));
    final status = await updates.status();
    expect(status.available, isTrue);
    expect(status.mandatory, isFalse);
    expect(status.latest!.notes, 'Reportes');

    now = now.add(const Duration(hours: 6));
    await updates.checkIfDue();
    expect(cloud.requests, hasLength(2));

    await updates.checkIfDue(force: true);
    expect(cloud.requests, hasLength(3));
    expect(cloud.requests.last.headers['Authorization'], 'Bearer crt_x');

    // Otro arranque pregunta aunque no hayan pasado 6 horas.
    await service().checkIfDue();
    expect(cloud.requests, hasLength(4));
  });

  test(
    'una version por debajo de la minima es obligatoria (CA-009-02)',
    () async {
      cloud.on('/api/v1/app-version', 200, versionJson(min: '0.3.1'));
      final updates = service();
      await updates.checkIfDue();
      expect((await updates.status()).mandatory, isTrue);
      expect((await service(current: '0.4.0').status()).available, isFalse);
    },
  );

  test('sin token no pregunta', () async {
    final updates = UpdateService(
      api: ApiClient(baseUrl: 'https://pos.test', httpClient: cloud.client),
      tokens: MemoryTokenStore(),
      db: db,
      current: '0.1.0',
      client: cloud.client,
      downloads: () async => dir,
    );
    await updates.checkIfDue();
    expect(cloud.requests, isEmpty);
  });

  test('instala solo si la huella coincide (RNF-009-02)', () async {
    final good = sha256.convert(utf8.encode('APK')).toString();
    cloud.routes['/descargar/android/0.4.0'] = (_) => http.Response('APK', 200);
    final updates = service();
    final progress = <double>[];

    await updates.downloadAndInstall(
      ReleaseDto.fromJson(
        (versionJson(sha: good)['latest'])! as Map<String, Object?>,
      ),
      onProgress: progress.add,
    );
    expect(installer.content, 'APK');
    expect(progress.last, 1);

    installer.installed = null;
    await expectLater(
      updates.downloadAndInstall(
        ReleaseDto.fromJson(
          (versionJson(sha: 'f' * 64)['latest'])! as Map<String, Object?>,
        ),
      ),
      throwsA(isA<UpdateCorrupt>()),
    );
    expect(installer.installed, isNull);
    expect(dir.listSync(), isEmpty);
    expect(const UpdateCorrupt().toString(), contains('huella'));

    await expectLater(
      updates.downloadAndInstall(
        ReleaseDto.fromJson(
          (versionJson(latest: '0.5.0', sha: good)['latest'])!
              as Map<String, Object?>,
        ),
      ),
      throwsA(isA<Exception>()),
    );
  });
}
