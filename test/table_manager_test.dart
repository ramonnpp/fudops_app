import 'package:fudops_app/features/admin/screens/table_manager_screen.dart';
import 'package:fudops_app/models/staff_model.dart';
import 'package:fudops_app/models/table_model.dart';
import 'package:fudops_app/services/table_manager_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Service palsu berbasis memori — tidak menyentuh Supabase.
class _FakeTableService implements TableManagerApi {
  _FakeTableService({List<TableModel>? tables}) : _tables = tables ?? [];

  final List<TableModel> _tables;
  bool throwOnLoad = false;
  int _nextId = 100;

  @override
  Future<List<TableModel>> getTables({bool includeInactive = true}) async {
    if (throwOnLoad) throw Exception('network down');
    return List.of(_tables);
  }

  @override
  Future<void> createTable(TableModel table) async {
    _tables.add(table.copyWith(id: _nextId++));
  }

  @override
  Future<void> updateTable(TableModel table) async {
    final i = _tables.indexWhere((t) => t.id == table.id);
    if (i >= 0) _tables[i] = table;
  }

  @override
  Future<void> setTableActive({required int id, required bool active}) async {
    final i = _tables.indexWhere((t) => t.id == id);
    if (i >= 0) _tables[i] = _tables[i].copyWith(isActive: active);
  }
}

StaffModel _staff(String role) =>
    StaffModel(id: 's1', name: 'Tester', pinCode: '111111', role: role);

TableModel _t(int id, String number,
        {String area = 'Indoor',
        int capacity = 4,
        String status = 'available',
        bool active = true}) =>
    TableModel(
      id: id,
      tableNumber: number,
      area: area,
      capacity: capacity,
      status: status,
      isActive: active,
    );

void main() {
  testWidgets('menampilkan daftar meja dan ringkasan', (tester) async {
    final fake = _FakeTableService(tables: [
      _t(1, 'T-01'),
      _t(2, 'T-02', status: 'occupied'),
      _t(3, 'T-03', active: false),
    ]);

    await tester.pumpWidget(MaterialApp(
      home: TableManagerScreen(staff: _staff('admin'), service: fake),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Manajemen Meja'), findsOneWidget);
    expect(find.text('Total: 3'), findsOneWidget);
    expect(find.text('Aktif: 2'), findsOneWidget);
    expect(find.text('Nonaktif: 1'), findsOneWidget);
    expect(find.text('Meja T-01'), findsOneWidget);
  });

  testWidgets('kasir tidak melihat tombol tambah/edit', (tester) async {
    final fake = _FakeTableService(tables: [_t(1, 'T-01')]);

    await tester.pumpWidget(MaterialApp(
      home: TableManagerScreen(staff: _staff('cashier'), service: fake),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Tambah Meja'), findsNothing);
    expect(find.byIcon(Icons.edit_rounded), findsNothing);
  });

  testWidgets('admin bisa tambah meja lewat dialog', (tester) async {
    final fake = _FakeTableService();

    await tester.pumpWidget(MaterialApp(
      home: TableManagerScreen(staff: _staff('admin'), service: fake),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tambah Meja'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Nomor Meja'), 'T-09');
    await tester.tap(find.text('Tambah').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(fake._tables.any((t) => t.tableNumber == 'T-09'), true);

    // Habiskan timer toast (3 dtk)
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('menonaktifkan meja terisi ditolak dengan peringatan',
      (tester) async {
    final fake = _FakeTableService(tables: [
      _t(1, 'T-01', status: 'occupied'),
    ]);

    await tester.pumpWidget(MaterialApp(
      home: TableManagerScreen(staff: _staff('admin'), service: fake),
    ));
    await tester.pumpAndSettle();

    // Ketuk switch meja terisi
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    // Alert muncul — meja tetap aktif (tidak berubah)
    expect(find.textContaining('Meja sedang terisi'), findsOneWidget);
    expect(fake._tables.first.isActive, true);

    // Tutup alert
    await tester.tap(find.text('Mengerti'));
    await tester.pumpAndSettle();
  });

  testWidgets('error load menampilkan tombol coba lagi', (tester) async {
    final fake = _FakeTableService()..throwOnLoad = true;

    await tester.pumpWidget(MaterialApp(
      home: TableManagerScreen(staff: _staff('admin'), service: fake),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Coba Lagi'), findsOneWidget);
  });
}
