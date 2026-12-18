import 'package:fudops_app/features/admin/screens/outlet_settings_screen.dart';
import 'package:fudops_app/models/outlet_settings_model.dart';
import 'package:fudops_app/models/staff_model.dart';
import 'package:fudops_app/services/outlet_settings_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Service palsu: tidak menyentuh Supabase sama sekali.
class _FakeOutletSettingsService implements OutletSettingsApi {
  _FakeOutletSettingsService({this.initial});
  final OutletSettingsModel? initial;
  OutletSettingsModel? saved;
  bool throwOnLoad = false;

  @override
  Future<OutletSettingsModel> getSettings() async {
    if (throwOnLoad) throw Exception('network down');
    return initial ?? OutletSettingsModel.defaults();
  }

  @override
  Future<OutletSettingsModel> getSettingsSafe() async {
    if (throwOnLoad) return OutletSettingsModel.defaults();
    return initial ?? OutletSettingsModel.defaults();
  }

  @override
  Future<void> saveSettings(OutletSettingsModel settings) async {
    saved = settings;
  }

  @override
  Stream<OutletSettingsModel> streamSettings() =>
      Stream.value(initial ?? OutletSettingsModel.defaults());
}

StaffModel _staff(String role) =>
    StaffModel(id: 's1', name: 'Tester', pinCode: '111111', role: role);

void main() {
  group('OutletSettingsModel', () {
    test('defaults() memakai nilai aman', () {
      final m = OutletSettingsModel.defaults();
      expect(m.taxPercentage, 10);
      expect(m.serviceChargePercentage, 0);
      expect(m.isTaxInclusive, false);
      expect(m.qrSessionDurationMinutes, 120);
    });

    test('fromMap membaca semua tipe dengan benar', () {
      final m = OutletSettingsModel.fromMap({
        'id': 'default',
        'outlet_name': 'Cabang A',
        'address': 'Jl. Mawar 1',
        'phone': '0812',
        'tax_percentage': 11,
        'service_charge_percentage': 5,
        'is_tax_inclusive': true,
        'qr_session_duration_minutes': 90,
        'qris_image_url': 'https://x/qris.png',
        'receipt_footer_text': 'Terima kasih',
        'guest_welcome_text': 'Selamat datang',
        'updated_at': '2026-12-18T10:00:00.000Z',
      });
      expect(m.outletName, 'Cabang A');
      expect(m.address, 'Jl. Mawar 1');
      expect(m.taxPercentage, 11);
      expect(m.serviceChargePercentage, 5);
      expect(m.isTaxInclusive, true);
      expect(m.qrSessionDurationMinutes, 90);
      expect(m.qrisImageUrl, 'https://x/qris.png');
      expect(m.updatedAt, isNotNull);
    });

    test('fromMap mengisi nilai default saat kolom null', () {
      final m = OutletSettingsModel.fromMap({
        'id': 'default',
        'outlet_name': null,
        'tax_percentage': null,
      });
      expect(m.outletName, 'FudOps Outlet');
      expect(m.taxPercentage, 10);
      expect(m.qrSessionDurationMinutes, 120);
    });

    test('toMap menghasilkan kunci sesuai kolom DB', () {
      final map = OutletSettingsModel.defaults().toMap();
      expect(map.containsKey('tax_percentage'), true);
      expect(map.containsKey('qr_session_duration_minutes'), true);
      expect(map.containsKey('qris_image_url'), true);
      // id tidak ikut dikirim lewat toMap (di-set terpisah oleh service)
      expect(map.containsKey('id'), false);
    });

    test('copyWith mengganti hanya field yang diminta', () {
      final m = OutletSettingsModel.defaults().copyWith(
        outletName: 'Baru',
        taxPercentage: 12,
      );
      expect(m.outletName, 'Baru');
      expect(m.taxPercentage, 12);
      expect(m.qrSessionDurationMinutes, 120); // tetap
    });
  });

  group('OutletSettingsScreen', () {
    testWidgets('admin melihat form dan bisa menyimpan', (tester) async {
      final fake = _FakeOutletSettingsService(
        initial: OutletSettingsModel.defaults().copyWith(
          outletName: 'Cabang Uji',
          taxPercentage: 10,
        ),
      );

      await tester.pumpWidget(MaterialApp(
        home: OutletSettingsScreen(staff: _staff('admin'), service: fake),
      ));
      await tester.pumpAndSettle();

      // Form tampil dengan nilai awal
      expect(find.text('Pengaturan Outlet'), findsOneWidget);
      expect(find.text('Cabang Uji'), findsOneWidget);

      // Tombol simpan di AppBar selalu terlihat — pakai itu untuk simpan.
      await tester.tap(find.text('Simpan'));
      // Beri waktu penyimpanan async selesai + toast muncul.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(fake.saved, isNotNull);
      expect(fake.saved!.outletName, 'Cabang Uji');

      // Habiskan sisa timer toast (3 detik) agar tidak ada pending timer.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('kasir read-only, tombol simpan tidak ada',
        (tester) async {
      final fake = _FakeOutletSettingsService();

      await tester.pumpWidget(MaterialApp(
        home: OutletSettingsScreen(staff: _staff('cashier'), service: fake),
      ));
      await tester.pumpAndSettle();

      // Banner read-only tampil, tombol simpan tidak
      expect(find.textContaining('Hanya Manajer / Admin'), findsOneWidget);
      expect(find.text('Simpan Pengaturan'), findsNothing);
    });

    testWidgets('error load menampilkan tombol coba lagi', (tester) async {
      final fake = _FakeOutletSettingsService()..throwOnLoad = true;

      await tester.pumpWidget(MaterialApp(
        home: OutletSettingsScreen(staff: _staff('admin'), service: fake),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Coba Lagi'), findsOneWidget);
    });
  });
}
