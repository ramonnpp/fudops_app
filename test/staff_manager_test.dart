import 'package:fudops_app/features/admin/screens/staff_manager_screen.dart';
import 'package:fudops_app/models/staff_model.dart';
import 'package:fudops_app/services/staff_manager_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Service palsu berbasis memori — tidak menyentuh Supabase.
class _FakeStaffService implements StaffManagerApi {
  _FakeStaffService({List<StaffModel>? staff}) : _staff = staff ?? [];

  final List<StaffModel> _staff;
  bool throwOnLoad = false;
  int _nextId = 100;

  @override
  Future<List<StaffModel>> getStaff({bool includeInactive = true}) async {
    if (throwOnLoad) throw Exception('network down');
    return List.of(_staff);
  }

  @override
  Future<bool> isPinTaken(String pin, {String? excludingId}) async {
    return _staff.any((s) =>
        s.pinCode == pin && s.isActive && s.id != excludingId);
  }

  @override
  Future<void> createStaff(StaffModel staff) async {
    _staff.add(staff.copyWith(id: 'id-${_nextId++}'));
  }

  @override
  Future<void> updateStaff(StaffModel staff) async {
    final i = _staff.indexWhere((s) => s.id == staff.id);
    if (i >= 0) _staff[i] = staff;
  }

  @override
  Future<void> setActive({required String id, required bool active}) async {
    final i = _staff.indexWhere((s) => s.id == id);
    if (i >= 0) _staff[i] = _staff[i].copyWith(isActive: active);
  }
}

StaffModel _staff(String role) =>
    StaffModel(id: 's1', name: 'Tester', pinCode: '111111', role: role);

StaffModel _member(String id, String name,
        {String pin = '222222', String role = 'cashier', bool active = true}) =>
    StaffModel(id: id, name: name, pinCode: pin, role: role, isActive: active);

void main() {
  testWidgets('menampilkan daftar staf', (tester) async {
    final fake = _FakeStaffService(staff: [
      _member('1', 'Budi', role: 'manager'),
      _member('2', 'Sari', role: 'cashier'),
    ]);

    await tester.pumpWidget(MaterialApp(
      home: StaffManagerScreen(staff: _staff('admin'), service: fake),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Manajemen Staf'), findsOneWidget);
    expect(find.text('Budi'), findsOneWidget);
    expect(find.text('Sari'), findsOneWidget);
  });

  testWidgets('kasir tidak melihat tombol tambah/edit', (tester) async {
    final fake = _FakeStaffService(staff: [_member('1', 'Budi')]);

    await tester.pumpWidget(MaterialApp(
      home: StaffManagerScreen(staff: _staff('cashier'), service: fake),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Tambah Staf'), findsNothing);
    expect(find.byIcon(Icons.edit_rounded), findsNothing);
  });

  testWidgets('admin bisa tambah staf dengan PIN unik', (tester) async {
    final fake = _FakeStaffService();

    await tester.pumpWidget(MaterialApp(
      home: StaffManagerScreen(staff: _staff('admin'), service: fake),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tambah Staf'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama Lengkap'), 'Rina');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'PIN 6 Digit'), '987654');
    await tester.tap(find.text('Tambah').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(fake._staff.any((s) => s.name == 'Rina'), true);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('PIN duplikat ditolak dengan peringatan', (tester) async {
    final fake = _FakeStaffService(staff: [
      _member('1', 'Budi', pin: '222222'),
    ]);

    await tester.pumpWidget(MaterialApp(
      home: StaffManagerScreen(staff: _staff('admin'), service: fake),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tambah Staf'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama Lengkap'), 'Rina');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'PIN 6 Digit'), '222222');
    await tester.tap(find.text('Tambah').last);
    await tester.pumpAndSettle();

    // Peringatan PIN dipakai, staf baru TIDAK ditambahkan
    expect(find.text('PIN sudah dipakai'), findsOneWidget);
    expect(fake._staff.any((s) => s.name == 'Rina'), false);

    await tester.tap(find.text('Mengerti'));
    await tester.pumpAndSettle();
  });

  testWidgets('error load menampilkan tombol coba lagi', (tester) async {
    final fake = _FakeStaffService()..throwOnLoad = true;

    await tester.pumpWidget(MaterialApp(
      home: StaffManagerScreen(staff: _staff('admin'), service: fake),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Coba Lagi'), findsOneWidget);
  });
}
