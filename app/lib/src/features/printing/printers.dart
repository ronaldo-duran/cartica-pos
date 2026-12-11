import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../data/db/database.dart';

/// Como llega la caja a la impresora en la fase 1:
/// - `network`: IP y puerto (9100) en Android y Windows.
/// - `windowsShare`: impresora USB compartida en Windows
///   (`\\localhost\NOMBRE`).
enum PrinterConnection {
  network('Red (IP)'),
  windowsShare('USB en Windows');

  const PrinterConnection(this.label);

  final String label;
}

/// Una impresora guardada en la caja (RF-005-01, RF-005-02).
class PrinterConfig {
  const PrinterConfig({
    required this.id,
    required this.name,
    required this.connection,
    required this.address,
    this.port = 9100,
    this.widthMm = 80,
    this.tickets = false,
    this.stationIds = const [],
    this.openDrawer = false,
    this.courierCopy = false,
  });

  factory PrinterConfig.fromJson(Map<String, Object?> json) => PrinterConfig(
    id: json['id']! as String,
    name: json['name']! as String,
    connection: PrinterConnection.values.byName(json['connection']! as String),
    address: json['address']! as String,
    port: json['port']! as int,
    widthMm: json['width_mm']! as int,
    tickets: json['tickets']! as bool,
    stationIds: (json['station_ids']! as List<Object?>).cast<String>(),
    openDrawer: json['open_drawer']! as bool,
    courierCopy: json['courier_copy']! as bool,
  );

  final String id;
  final String name;
  final PrinterConnection connection;
  final String address;
  final int port;
  final int widthMm;

  /// Imprime los tickets del cliente.
  final bool tickets;

  /// Estaciones cuyas comandas imprime.
  final List<String> stationIds;

  /// Abre el cajon monedero al imprimir el ticket (PA-005-02).
  final bool openDrawer;

  /// Imprime la copia del domiciliario con los datos del cliente.
  final bool courierCopy;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'connection': connection.name,
    'address': address,
    'port': port,
    'width_mm': widthMm,
    'tickets': tickets,
    'station_ids': stationIds,
    'open_drawer': openDrawer,
    'courier_copy': courierCopy,
  };
}

/// Las impresoras de esta caja, guardadas en la base local.
class PrinterStore {
  PrinterStore(this._db);

  static const key = 'printers';

  final AppDatabase _db;

  Future<List<PrinterConfig>> all() async {
    final raw = await _db.readSetting(key);
    if (raw == null) {
      return [];
    }
    return [
      for (final item in jsonDecode(raw) as List<Object?>)
        PrinterConfig.fromJson(item! as Map<String, Object?>),
    ];
  }

  Future<void> save(PrinterConfig printer) async {
    final list = [
      for (final p in await all())
        if (p.id != printer.id) p,
      printer,
    ];
    await _write(list);
  }

  Future<void> remove(String id) async => _write([
    for (final p in await all())
      if (p.id != id) p,
  ]);

  Future<void> _write(List<PrinterConfig> list) =>
      _db.writeSetting(key, jsonEncode([for (final p in list) p.toJson()]));
}

/// Manda bytes a una impresora.
abstract interface class PrinterTransport {
  Future<void> send(PrinterConfig printer, List<int> bytes);
}

class PrinterUnavailable implements Exception {
  const PrinterUnavailable(this.printer, this.reason);

  final String printer;
  final String reason;

  @override
  String toString() => 'No se pudo imprimir en $printer: $reason';
}

/// Red y USB compartida en Windows, sin paquetes extra.
class SystemPrinterTransport implements PrinterTransport {
  SystemPrinterTransport({
    this.timeout = const Duration(seconds: 4),
    bool? windows,
  }) : windows = windows ?? Platform.isWindows;

  final Duration timeout;

  /// La impresora compartida por nombre solo existe en Windows.
  final bool windows;

  @override
  Future<void> send(PrinterConfig printer, List<int> bytes) async {
    try {
      switch (printer.connection) {
        case PrinterConnection.network:
          final socket = await Socket.connect(
            printer.address,
            printer.port,
            timeout: timeout,
          );
          socket.add(bytes);
          await socket.flush().timeout(timeout);
          await socket.close();
        case PrinterConnection.windowsShare:
          if (!windows) {
            throw PrinterUnavailable(
              printer.name,
              'USB compartida solo en Windows',
            );
          }
          final name = printer.address.replaceAll(RegExp(r'^[\\/]+'), '');
          final path = name.contains(r'\')
              ? r'\\' + name
              : r'\\localhost\' + name;
          await File(path).writeAsBytes(bytes, flush: true).timeout(timeout);
      }
    } on SocketException catch (e) {
      throw PrinterUnavailable(printer.name, e.message);
    } on FileSystemException catch (e) {
      throw PrinterUnavailable(printer.name, e.message);
    } on TimeoutException {
      throw PrinterUnavailable(printer.name, 'no respondio');
    }
  }
}
