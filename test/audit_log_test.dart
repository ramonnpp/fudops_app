import 'package:fudops_app/features/admin/screens/audit_log_screen.dart';
import 'package:fudops_app/models/activity_log_model.dart';
import 'package:fudops_app/models/staff_model.dart';
import 'package:fudops_app/services/audit_service.dart';
import 'package:fudops_app/services/staff_manager_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAudit implements AuditApi {
  _FakeAudit({List<ActivityLogModel>? logs}) : _logs = logs ?? [];
  final List<ActivityLogModel> _logs;
  bool throwOnLoad = false;

  @override
  Future<void> log({
    required String actionType,
    required String description,
    String? staffId,
    String? authorizedBy,
    String? outletId,
    String? referenceTable,
    String? referenceId,
    Map<String, dynamic>? metadata,
  }) async {}

  @override
  Future<List<ActivityLogModel>> getLogs({
    String? actionType,
    String? search,
    int limit = 100,
  }) async {
    if (throwOnLoad) throw Exception('network down');
    return _logs.where((l) {
      final matchType =
          actionType == null || actionType.isEmpty || l.actionType == actionType;
      final matchSearch = search == null ||
          search.trim().isEmpty ||
          l.description.toLowerCase().contains(search.toLowerCase());
      return matchType && matchSearch;
    }).toList();
  }
}

class _FakeStaff implements StaffManagerApi {
  _FakeStaff(this._staff);
  final List<StaffModel> _staff;
  @override
  Future<List<StaffModel>> getStaff({bool includeInactive = true}) async =>
      _staff;
  @override
  Future<bool> isPinTaken(String pin, {String? excludingId}) async => false;
  @override
  Future<void> createStaff(StaffModel staff) async {}
  @override
  Future<void> updateStaff(StaffModel staff) async {}
  @override
  Future<void> setActive({required String id, required bool active}) async {}
}

StaffModel _staff(String role) =>
    StaffModel(id: 's1', name: 'Tester', pinCode: '111111', role: role);

ActivityLogModel _log(String id, String type, String desc,
        {String? staffId, DateTime? at}) =>
    ActivityLogModel(
      id: id,
      actionType: type,
      description: desc,
      staffId: staffId,
      createdAt: at ?? DateTime(2026, 12, 18, 10, 30),
    );

void main() {
  testWidgets('menampilkan log dengan label & nama staf', (tester) async {
    final audit = _FakeAudit(logs: [
      _log('1', AuditAction.forceCloseSession,
          'Tutup paksa sesi Meja T-01 tanpa pelunasan.', staffId: 'st1'),
      _log('2', AuditAction.updateMenuPrice, 'Ubah harga "Es Kopi".',
          staffId: 'st2'),
    ]);
    final staff = _FakeStaff([
      StaffModel(id: 'st1', name: 'Ayu', pinCode: '111111', role: 'cashier'),
      StaffModel(id: 'st2', name: 'Ramon', pinCode: '222222', role: 'admin'),
    ]);

    await tester.pumpWidget(MaterialApp(
      home: AuditLogScreen(
        staff: _staff('admin'),
        auditService: audit,
        staffService: staff,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Audit Log'), findsOneWidget);
    expect(find.text('Tutup Sesi Paksa'), findsOneWidget);
    expect(find.text('Ubah Harga Menu'), findsOneWidget);
    expect(find.textContaining('Oleh: Ayu'), findsOneWidget);
  });

  testWidgets('kasir tidak boleh melihat konten', (tester) async {
    final audit = _FakeAudit();
    final staff = _FakeStaff([]);

    await tester.pumpWidget(MaterialApp(
      home: AuditLogScreen(
        staff: _staff('cashier'),
        auditService: audit,
        staffService: staff,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('Hanya Manajer / Admin'), findsOneWidget);
  });

  testWidgets('filter aksi menyaring log', (tester) async {
    final audit = _FakeAudit(logs: [
      _log('1', AuditAction.forceCloseSession, 'Tutup paksa sesi Meja T-01.'),
      _log('2', AuditAction.updateMenuPrice, 'Ubah harga menu.'),
    ]);
    final staff = _FakeStaff([]);

    await tester.pumpWidget(MaterialApp(
      home: AuditLogScreen(
        staff: _staff('admin'),
        auditService: audit,
        staffService: staff,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Ubah Harga Menu'), findsOneWidget);

    // Ketuk filter "Tutup Paksa"
    await tester.tap(find.text('Tutup Paksa'));
    await tester.pumpAndSettle();

    expect(find.text('Tutup Sesi Paksa'), findsOneWidget);
    expect(find.text('Ubah Harga Menu'), findsNothing);
  });

  testWidgets('kosong menampilkan pesan belum ada aktivitas', (tester) async {
    final audit = _FakeAudit(logs: []);
    final staff = _FakeStaff([]);

    await tester.pumpWidget(MaterialApp(
      home: AuditLogScreen(
        staff: _staff('admin'),
        auditService: audit,
        staffService: staff,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada aktivitas tercatat'), findsOneWidget);
  });

  testWidgets('error load menampilkan tombol coba lagi', (tester) async {
    final audit = _FakeAudit()..throwOnLoad = true;
    final staff = _FakeStaff([]);

    await tester.pumpWidget(MaterialApp(
      home: AuditLogScreen(
        staff: _staff('admin'),
        auditService: audit,
        staffService: staff,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Coba Lagi'), findsOneWidget);
  });
}
