import 'dart:convert';

import 'package:cartica_pos/src/data/api/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  late FakeCloud cloud;
  late ApiClient api;

  setUp(() {
    cloud = FakeCloud();
    api = ApiClient(baseUrl: 'https://nube.test', httpClient: cloud.client);
  });

  test('vincula con el ejemplo del contrato', () async {
    cloud.on('/api/v1/registers/link', 201, contractExample('link-response'));

    final result = await api.link(
      code: 'ABCD2345',
      deviceName: 'Tablet',
      platform: 'android',
      appVersion: '0.1.0',
    );

    expect(result.token, startsWith('crt_'));
    expect(result.bootstrap.register.prefix, 'C1');
    expect(result.bootstrap.merchant.timezone, 'America/Bogota');
    expect(result.bootstrap.staff.single.role, 'owner');
    expect(result.bootstrap.serverTime.isUtc, isTrue);
    final sent = cloud.requests.single;
    expect(sent.method, 'POST');
    expect(sent.headers['Content-Type'], startsWith('application/json'));
    expect(jsonDecode(sent.body), {
      'code': 'ABCD2345',
      'device_name': 'Tablet',
      'platform': 'android',
      'app_version': '0.1.0',
    });
  });

  test('manda el token en bootstrap y ping', () async {
    cloud
      ..on('/api/v1/bootstrap', 200, contractExample('bootstrap'))
      ..on('/api/v1/ping', 200, contractExample('ping'));

    final data = await api.bootstrap('crt_x');
    final ping = await api.ping('crt_x');

    expect(data.staff, hasLength(1));
    expect(ping.minAppVersion, '0.1.0');
    expect(cloud.requests.first.headers['Authorization'], 'Bearer crt_x');
  });

  test('distingue la caja revocada del token desconocido', () async {
    cloud.on('/api/v1/ping', 401, contractExample('error-register-revoked'));
    await expectLater(api.ping('t'), throwsA(isA<ApiRegisterRevoked>()));

    cloud.on('/api/v1/ping', 401, {'error': 'unauthenticated'});
    await expectLater(api.ping('t'), throwsA(isA<ApiUnauthenticated>()));
  });

  test('entrega los errores de validacion por campo', () async {
    cloud.on('/api/v1/registers/link', 422, {
      'message': 'Codigo invalido',
      'errors': {
        'code': ['El codigo no es valido o ya vencio.'],
      },
    });

    try {
      await api.link(
        code: 'X',
        deviceName: 'd',
        platform: 'android',
        appVersion: '0.1.0',
      );
      fail('debio fallar');
    } on ApiValidation catch (e) {
      expect(e.message, 'Codigo invalido');
      expect(e.errors['code'], ['El codigo no es valido o ya vencio.']);
    }
  });

  test('trata la falta de red como fuera de linea', () async {
    cloud.offline = true;
    await expectLater(api.ping('t'), throwsA(isA<ApiOffline>()));
  });

  test('reporta otros errores con su codigo', () async {
    cloud.on('/api/v1/ping', 500, {'message': 'error'});
    await expectLater(
      api.ping('t'),
      throwsA(
        isA<ApiServerError>()
            .having((e) => e.statusCode, 'statusCode', 500)
            .having((e) => e.toString(), 'mensaje', contains('500')),
      ),
    );
  });
}
