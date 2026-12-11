import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../core/clock.dart';
import '../../core/config.dart';
import '../../data/api/api_client.dart';
import '../../data/db/database.dart';
import '../../data/secure/token_store.dart';
import '../auth/pin_authenticator.dart';
import '../events/event_recorder.dart';
import '../linking/link_service.dart';
import '../menu/menu_repository.dart';
import '../menu/menu_sync.dart';
import '../orders/order_repository.dart';
import '../printing/print_service.dart';
import '../printing/printers.dart';
import '../shift/shift_repository.dart';
import '../sync/outbox_uploader.dart';
import '../sync/sync_service.dart';
import '../updates/update_service.dart';
import 'local_store.dart';

/// Dependencias de la app. `main` y las pruebas sobreescriben la base, el
/// almacen del token y el cliente HTTP.
final configProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);

final clockProvider = Provider<Clock>((ref) => systemClock);

final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider se sobreescribe en main'),
);

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    baseUrl: ref.watch(configProvider).apiBaseUrl,
    httpClient: ref.watch(httpClientProvider),
    appVersion: ref.watch(configProvider).appVersion,
  ),
);

final localStoreProvider = Provider<LocalStore>(
  (ref) => LocalStore(ref.watch(databaseProvider)),
);

final linkServiceProvider = Provider<LinkService>(
  (ref) => LinkService(
    api: ref.watch(apiClientProvider),
    tokens: ref.watch(tokenStoreProvider),
    store: ref.watch(localStoreProvider),
    appVersion: ref.watch(configProvider).appVersion,
    platform: Platform.isWindows ? 'windows' : 'android',
    deviceName: Platform.localHostname,
    clock: ref.watch(clockProvider),
  ),
);

final pinAuthenticatorProvider = Provider<PinAuthenticator>(
  (ref) => PinAuthenticator(
    ref.watch(localStoreProvider),
    clock: ref.watch(clockProvider),
  ),
);

final eventRecorderProvider = Provider<EventRecorder>(
  (ref) => EventRecorder(
    ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
  ),
);

final menuRepositoryProvider = Provider<MenuRepository>(
  (ref) => MenuRepository(
    ref.watch(databaseProvider),
    ref.watch(eventRecorderProvider),
  ),
);

final menuSyncProvider = Provider<MenuSync>(
  (ref) => MenuSync(
    api: ref.watch(apiClientProvider),
    tokens: ref.watch(tokenStoreProvider),
    menu: ref.watch(menuRepositoryProvider),
  ),
);

final outboxUploaderProvider = Provider<OutboxUploader>(
  (ref) => OutboxUploader(
    api: ref.watch(apiClientProvider),
    tokens: ref.watch(tokenStoreProvider),
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
  ),
);

final updateServiceProvider = Provider<UpdateService>(
  (ref) => UpdateService(
    api: ref.watch(apiClientProvider),
    tokens: ref.watch(tokenStoreProvider),
    db: ref.watch(databaseProvider),
    current: ref.watch(configProvider).appVersion,
    client: ref.watch(httpClientProvider),
    downloads: getTemporaryDirectory,
    clock: ref.watch(clockProvider),
  ),
);

final syncServiceProvider = Provider<SyncService>(
  (ref) => SyncService(
    updates: ref.watch(updateServiceProvider),
    uploader: ref.watch(outboxUploaderProvider),
    link: ref.watch(linkServiceProvider),
    menu: ref.watch(menuSyncProvider),
    store: ref.watch(localStoreProvider),
    clock: ref.watch(clockProvider),
  ),
);

final orderRepositoryProvider = Provider<OrderRepository>(
  (ref) => OrderRepository(
    ref.watch(databaseProvider),
    ref.watch(eventRecorderProvider),
    ref.watch(localStoreProvider),
  ),
);

final salesLedgerProvider = Provider<SalesLedger>(
  (ref) => OrderSalesLedger(
    ref.watch(databaseProvider),
    ref.watch(orderRepositoryProvider),
  ),
);

final shiftRepositoryProvider = Provider<ShiftRepository>(
  (ref) => ShiftRepository(
    ref.watch(databaseProvider),
    ref.watch(eventRecorderProvider),
    sales: ref.watch(salesLedgerProvider),
  ),
);

final printerStoreProvider = Provider<PrinterStore>(
  (ref) => PrinterStore(ref.watch(databaseProvider)),
);

final printerTransportProvider = Provider<PrinterTransport>(
  (ref) => SystemPrinterTransport(),
);

final printServiceProvider = Provider<PrintService>(
  (ref) => PrintService(
    db: ref.watch(databaseProvider),
    printers: ref.watch(printerStoreProvider),
    store: ref.watch(localStoreProvider),
    transport: ref.watch(printerTransportProvider),
    clock: ref.watch(clockProvider),
  ),
);
