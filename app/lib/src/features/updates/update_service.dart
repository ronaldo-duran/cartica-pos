import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../../core/clock.dart';
import '../../core/semver.dart';
import '../../data/api/api_client.dart';
import '../../data/api/models.dart';
import '../../data/db/database.dart';
import '../../data/secure/token_store.dart';

/// Lo que la caja sabe de las versiones (RF-009-03, RF-009-04).
class UpdateStatus {
  const UpdateStatus({
    required this.current,
    required this.minVersion,
    this.latest,
  });

  final String current;
  final String minVersion;
  final ReleaseDto? latest;

  /// La version de la caja ya no es compatible: no abre pedidos nuevos.
  bool get mandatory => compareVersions(current, minVersion) < 0;

  /// Hay una version nueva para instalar.
  bool get available =>
      latest != null && compareVersions(latest!.version, current) > 0;
}

class UpdateCorrupt implements Exception {
  const UpdateCorrupt();

  @override
  String toString() =>
      'El archivo descargado no coincide con la huella. Intenta otra vez.';
}

/// Instala el archivo ya verificado.
abstract interface class AppInstaller {
  Future<void> install(File file);
}

/// Android abre el instalador del sistema; Windows corre el instalador y
/// cierra la app para que pueda reemplazarla.
class PlatformInstaller implements AppInstaller {
  const PlatformInstaller();

  static const _channel = MethodChannel('cartica_pos/installer');

  @override
  Future<void> install(File file) async {
    if (Platform.isAndroid) {
      await _channel.invokeMethod<void>('installApk', {'path': file.path});
      return;
    }
    if (Platform.isWindows) {
      await Process.start(file.path, [
        '/SILENT',
        '/CLOSEAPPLICATIONS',
      ], mode: ProcessStartMode.detached);
      exit(0);
    }
    throw UnsupportedError('Esta plataforma no se actualiza sola.');
  }
}

/// Revisa versiones cada 6 horas y descarga la nueva con su huella
/// verificada (RF-009-04, RNF-009-02).
class UpdateService {
  UpdateService({
    required this.api,
    required this.tokens,
    required this.db,
    required this.current,
    required this.client,
    required this.downloads,
    this.installer = const PlatformInstaller(),
    this.clock = systemClock,
    this.every = const Duration(hours: 6),
  });

  static const key = 'app_update';

  final ApiClient api;
  final TokenStore tokens;
  final AppDatabase db;
  final String current;
  final http.Client client;

  /// Carpeta donde se baja el instalador.
  final Future<Directory> Function() downloads;
  final AppInstaller installer;
  final Clock clock;
  final Duration every;

  /// Pregunta a la nube si ya toca. La primera vez de cada arranque siempre
  /// pregunta. Los errores de red se los deja a quien llama.
  Future<void> checkIfDue({bool force = false}) async {
    final saved = await _read();
    final checkedAt = DateTime.tryParse(saved?['checked_at'] as String? ?? '');
    if (!force &&
        _checkedThisRun &&
        checkedAt != null &&
        clock().difference(checkedAt) < every) {
      return;
    }
    final token = await tokens.read();
    if (token == null) {
      return;
    }
    final info = await api.appVersionInfo(token);
    _checkedThisRun = true;
    await db.writeSetting(
      key,
      jsonEncode({
        'checked_at': clock().toUtc().toIso8601String(),
        'min_version': info.minVersion,
        'latest': info.latest?.toJson(),
      }),
    );
  }

  bool _checkedThisRun = false;

  /// Lo ultimo que se supo; sin red sirve lo guardado.
  Future<UpdateStatus> status() async {
    final saved = await _read();
    final latest = saved?['latest'];
    return UpdateStatus(
      current: current,
      minVersion: saved?['min_version'] as String? ?? '0.0.0',
      latest: latest is Map<String, Object?>
          ? ReleaseDto.fromJson(latest)
          : null,
    );
  }

  /// Baja el archivo, compara la huella y lo instala. Si la huella no
  /// coincide, borra el archivo y no instala.
  Future<void> downloadAndInstall(
    ReleaseDto release, {
    void Function(double progress)? onProgress,
  }) async {
    final dir = await downloads();
    // Windows solo ejecuta el instalador si termina en .exe.
    final file = File(
      '${dir.path}${Platform.pathSeparator}cartica-pos-${release.version}'
      '${Platform.isWindows ? '.exe' : '.apk'}',
    );
    final response = await client.send(
      http.Request('GET', Uri.parse(release.url)),
    );
    if (response.statusCode != 200) {
      throw ApiServerError(response.statusCode);
    }
    final sink = file.openWrite();
    final hash = _DigestSink();
    final hasher = sha256.startChunkedConversion(hash);
    var received = 0;
    await for (final chunk in response.stream) {
      sink.add(chunk);
      hasher.add(chunk);
      received += chunk.length;
      if (release.size > 0) {
        onProgress?.call(received / release.size);
      }
    }
    await sink.close();
    hasher.close();
    if (hash.value.toString() != release.sha256.toLowerCase()) {
      await file.delete();
      throw const UpdateCorrupt();
    }
    await installer.install(file);
  }

  Future<Map<String, Object?>?> _read() async {
    final raw = await db.readSetting(key);
    return raw == null ? null : jsonDecode(raw) as Map<String, Object?>;
  }
}

/// Junta el resultado de la conversion por partes del hash.
class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest event) => value = event;

  @override
  void close() {}
}
