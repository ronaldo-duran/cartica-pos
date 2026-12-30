import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ulid.dart';
import '../data/db/database.dart';
import '../features/printing/printers.dart';
import '../features/session/providers.dart';
import 'print_feedback.dart';
import 'theme/cartica_theme.dart';
import 'widgets/cartica_scaffold.dart';
import 'widgets/form_body.dart';

final stationsProvider = FutureProvider.autoDispose<List<Station>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.stations).get();
});

final printersProvider = FutureProvider.autoDispose<List<PrinterConfig>>(
  (ref) => ref.watch(printerStoreProvider).all(),
);

/// Impresoras de esta caja (HU-005-01). Solo el dueno entra.
class PrintersScreen extends ConsumerWidget {
  const PrintersScreen({super.key});

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, [
    PrinterConfig? p,
  ]) async {
    final saved = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => PrinterForm(printer: p)));
    if (saved == true) {
      ref.invalidate(printersProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final printers = ref.watch(printersProvider);
    final c = CarticaColors.of(context);
    return CarticaScaffold(
      title: 'Impresoras',
      child: switch (printers) {
        AsyncData(:final value) => FormBody(
          children: [
            if (value.isEmpty)
              Text(
                'Sin impresoras. La caja vende igual; agrega una para imprimir '
                'comandas y tickets.',
                style: TextStyle(fontSize: 16, color: c.muted),
              ),
            for (final p in value)
              Panel(
                padding: EdgeInsets.zero,
                child: ListTile(
                  key: Key('printer-${p.id}'),
                  title: Text(p.name),
                  subtitle: Text(
                    '${p.connection.label} · ${p.address} · ${p.widthMm} mm'
                    '${p.tickets ? ' · tickets' : ''}${_stations(p)}',
                  ),
                  onTap: () => _edit(context, ref, p),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: Key('printer-test-${p.id}'),
                        tooltip: 'Página de prueba',
                        icon: const Icon(Icons.print_outlined),
                        onPressed: () {
                          final messenger = ScaffoldMessenger.of(context);
                          printInBackground(messenger, () async {
                            final failures = await ref
                                .read(printServiceProvider)
                                .printTest(p);
                            if (failures.isEmpty) {
                              messenger.showSnackBar(
                                const SnackBar(content: Text('Prueba enviada')),
                              );
                            }
                            return failures;
                          });
                        },
                      ),
                      IconButton(
                        key: Key('printer-delete-${p.id}'),
                        tooltip: 'Quitar',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await ref.read(printerStoreProvider).remove(p.id);
                          ref.invalidate(printersProvider);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            FilledButton.icon(
              key: const Key('printer-add'),
              icon: const Icon(Icons.add),
              label: const Text('Agregar impresora'),
              onPressed: () => _edit(context, ref),
            ),
          ],
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  static String _stations(PrinterConfig p) => switch (p.stationIds.length) {
    0 => '',
    1 => ' · 1 estación',
    final n => ' · $n estaciones',
  };
}

/// Datos de una impresora: conexion, ancho y que imprime (RF-005-02).
class PrinterForm extends ConsumerStatefulWidget {
  const PrinterForm({this.printer, super.key});

  final PrinterConfig? printer;

  @override
  ConsumerState<PrinterForm> createState() => _PrinterFormState();
}

class _PrinterFormState extends ConsumerState<PrinterForm> {
  late final _name = TextEditingController(text: widget.printer?.name ?? '');
  late final _address = TextEditingController(
    text: widget.printer?.address ?? '',
  );
  late final _port = TextEditingController(
    text: '${widget.printer?.port ?? 9100}',
  );
  late var _connection =
      widget.printer?.connection ?? PrinterConnection.network;
  late var _width = widget.printer?.widthMm ?? 80;
  late var _tickets = widget.printer?.tickets ?? true;
  late final _stations = {...?widget.printer?.stationIds};
  late var _drawer = widget.printer?.openDrawer ?? false;
  late var _courier = widget.printer?.courierCopy ?? false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _port.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final port = int.tryParse(_port.text.trim());
    if (_name.text.trim().isEmpty || _address.text.trim().isEmpty) {
      setState(() => _error = 'Escribe el nombre y la dirección.');
      return;
    }
    if (_connection == PrinterConnection.network &&
        (port == null || port < 1 || port > 65535)) {
      setState(() => _error = 'El puerto va de 1 a 65535 (casi siempre 9100).');
      return;
    }
    await ref
        .read(printerStoreProvider)
        .save(
          PrinterConfig(
            id: widget.printer?.id ?? UlidGenerator().next(),
            name: _name.text.trim(),
            connection: _connection,
            address: _address.text.trim(),
            port: port ?? 9100,
            widthMm: _width,
            tickets: _tickets,
            stationIds: _stations.toList(),
            openDrawer: _drawer,
            courierCopy: _courier,
          ),
        );
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stations = ref.watch(stationsProvider).value ?? const <Station>[];
    return CarticaScaffold(
      title: 'Impresora',
      child: FormBody(
        children: [
          TextField(
            key: const Key('printer-name'),
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Nombre (Cocina, Caja)',
            ),
          ),
          SegmentedButton<PrinterConnection>(
            key: const Key('printer-connection'),
            segments: [
              for (final c in PrinterConnection.values)
                ButtonSegment(value: c, label: Text(c.label)),
            ],
            selected: {_connection},
            onSelectionChanged: (s) => setState(() => _connection = s.first),
          ),
          TextField(
            key: const Key('printer-address'),
            controller: _address,
            decoration: InputDecoration(
              labelText: _connection == PrinterConnection.network
                  ? 'IP de la impresora'
                  : 'Nombre compartido en Windows',
              helperText: _connection == PrinterConnection.network
                  ? 'Ejemplo: 192.168.1.50'
                  : r'Comparte la impresora en Windows y escribe su nombre: POS80',
            ),
          ),
          if (_connection == PrinterConnection.network)
            TextField(
              key: const Key('printer-port'),
              controller: _port,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Puerto'),
            ),
          SegmentedButton<int>(
            key: const Key('printer-width'),
            segments: const [
              ButtonSegment(value: 58, label: Text('58 mm')),
              ButtonSegment(value: 80, label: Text('80 mm')),
            ],
            selected: {_width},
            onSelectionChanged: (s) => setState(() => _width = s.first),
          ),
          SwitchListTile(
            key: const Key('printer-tickets'),
            title: const Text('Imprime los tickets del cliente'),
            value: _tickets,
            onChanged: (v) => setState(() => _tickets = v),
          ),
          if (_tickets) ...[
            SwitchListTile(
              key: const Key('printer-drawer'),
              title: const Text('Abre el cajón monedero al cobrar'),
              value: _drawer,
              onChanged: (v) => setState(() => _drawer = v),
            ),
            SwitchListTile(
              key: const Key('printer-courier'),
              title: const Text(
                'Copia para el domiciliario con los datos del cliente',
              ),
              value: _courier,
              onChanged: (v) => setState(() => _courier = v),
            ),
          ],
          for (final st in stations)
            CheckboxListTile(
              key: Key('printer-station-${st.id}'),
              title: Text('Comandas de ${st.name}'),
              value: _stations.contains(st.id),
              onChanged: (on) => setState(
                () =>
                    on == true ? _stations.add(st.id) : _stations.remove(st.id),
              ),
            ),
          if (_error != null)
            ErrorText(_error!, key: const Key('printer-error')),
          FilledButton(
            key: const Key('printer-save'),
            onPressed: _save,
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}
