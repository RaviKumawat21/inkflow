import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../rendering/painters/background_painter.dart';

// Generates app_database.g.dart when we run build_runner
part 'app_database.g.dart';

// ─── Table Definitions ──────────────────────────────────────

@DataClassName('NotebookEntry')
class Notebooks extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withLength(min: 1, max: 255)();
  TextColumn get coverColor => text().withDefault(const Constant('#6C63FF'))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get pageCount => integer().withDefault(const Constant(1))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('PageEntry')
class NotePages extends Table {
  TextColumn get id => text()();
  TextColumn get notebookId => text().references(Notebooks, #id, onDelete: KeyAction.cascade)();
  IntColumn get pageNumber => integer()();
  IntColumn get background => intEnum<PageBackground>().withDefault(Constant(PageBackground.dotted.index))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

// ─── Database Class ─────────────────────────────────────────

@DriftDatabase(tables: [Notebooks, NotePages])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        // Implement migrations here when schema changes
      },
      beforeOpen: (details) async {
        // Enable foreign keys for SQLite
        await customStatement('PRAGMA foreign_keys = ON');
      },
    );
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'inkflow', 'inkflow.sqlite'));

    // Create the directory if it doesn't exist
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }

    return NativeDatabase.createInBackground(file);
  });
}
