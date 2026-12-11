/// Formatos de la API v1 (docs/contracts/api-v1.md).
library;

class MerchantDto {
  const MerchantDto({
    required this.id,
    required this.name,
    required this.timezone,
  });

  factory MerchantDto.fromJson(Map<String, Object?> json) => MerchantDto(
    id: json['id']! as String,
    name: json['name']! as String,
    timezone: json['timezone']! as String,
  );

  final String id;
  final String name;
  final String timezone;
}

class RegisterDto {
  const RegisterDto({
    required this.id,
    required this.name,
    required this.prefix,
  });

  factory RegisterDto.fromJson(Map<String, Object?> json) => RegisterDto(
    id: json['id']! as String,
    name: json['name']! as String,
    prefix: json['prefix']! as String,
  );

  final String id;
  final String name;
  final String prefix;
}

class StaffDto {
  const StaffDto({
    required this.id,
    required this.name,
    required this.role,
    required this.pinHash,
    required this.isActive,
  });

  factory StaffDto.fromJson(Map<String, Object?> json) => StaffDto(
    id: json['id']! as String,
    name: json['name']! as String,
    role: json['role']! as String,
    pinHash: json['pin_hash']! as String,
    isActive: json['is_active']! as bool,
  );

  final String id;
  final String name;
  final String role;
  final String pinHash;
  final bool isActive;
}

/// Respuesta de `GET /api/v1/bootstrap` y cuerpo de la vinculacion.
class BootstrapDto {
  const BootstrapDto({
    required this.merchant,
    required this.register,
    required this.staff,
    required this.serverTime,
  });

  factory BootstrapDto.fromJson(Map<String, Object?> json) => BootstrapDto(
    merchant: MerchantDto.fromJson(json['merchant']! as Map<String, Object?>),
    register: RegisterDto.fromJson(json['register']! as Map<String, Object?>),
    staff: (json['staff']! as List<Object?>)
        .map((e) => StaffDto.fromJson(e! as Map<String, Object?>))
        .toList(),
    serverTime: DateTime.parse(json['server_time']! as String),
  );

  final MerchantDto merchant;
  final RegisterDto register;
  final List<StaffDto> staff;
  final DateTime serverTime;
}

/// Respuesta de `POST /api/v1/registers/link`.
class LinkResultDto {
  const LinkResultDto({required this.token, required this.bootstrap});

  factory LinkResultDto.fromJson(Map<String, Object?> json) => LinkResultDto(
    token: json['token']! as String,
    bootstrap: BootstrapDto.fromJson(json),
  );

  final String token;
  final BootstrapDto bootstrap;
}

/// Respuesta de `GET /api/v1/ping`.
class PingDto {
  const PingDto({required this.serverTime, required this.minAppVersion});

  factory PingDto.fromJson(Map<String, Object?> json) => PingDto(
    serverTime: DateTime.parse(json['server_time']! as String),
    minAppVersion: json['min_app_version']! as String,
  );

  final DateTime serverTime;
  final String minAppVersion;
}

/// Version publicada de la app (spec 009).
class ReleaseDto {
  const ReleaseDto({
    required this.version,
    required this.minVersion,
    required this.url,
    required this.sha256,
    required this.size,
    this.notes,
  });

  factory ReleaseDto.fromJson(Map<String, Object?> json) => ReleaseDto(
    version: json['version']! as String,
    minVersion: json['min_version']! as String,
    url: json['url']! as String,
    sha256: json['sha256']! as String,
    size: json['size']! as int,
    notes: json['notes'] as String?,
  );

  final String version;
  final String minVersion;
  final String url;
  final String sha256;
  final int size;
  final String? notes;

  Map<String, Object?> toJson() => {
    'version': version,
    'min_version': minVersion,
    'url': url,
    'sha256': sha256,
    'size': size,
    'notes': notes,
  };
}

/// Respuesta de `GET /api/v1/app-version` (RF-009-03).
class AppVersionDto {
  const AppVersionDto({required this.minVersion, this.latest});

  factory AppVersionDto.fromJson(Map<String, Object?> json) => AppVersionDto(
    minVersion: json['min_version']! as String,
    latest: json['latest'] == null
        ? null
        : ReleaseDto.fromJson(json['latest']! as Map<String, Object?>),
  );

  final String minVersion;
  final ReleaseDto? latest;
}
