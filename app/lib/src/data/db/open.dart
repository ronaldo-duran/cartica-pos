import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'database.dart';

/// Abre la base de la caja en la carpeta de soporte de la app.
///
/// Corre en un isolate aparte para no trabar la interfaz.
AppDatabase openAppDatabase() {
  return AppDatabase(
    LazyDatabase(() async {
      final dir = await getApplicationSupportDirectory();
      final file = File(p.join(dir.path, 'cartica_pos.sqlite'));
      return NativeDatabase.createInBackground(file);
    }),
  );
}
