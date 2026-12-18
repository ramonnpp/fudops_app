import 'package:fudops_app/features/admin/screens/menu_manager_screen.dart';
import 'package:fudops_app/models/activity_log_model.dart';
import 'package:fudops_app/models/category_model.dart';
import 'package:fudops_app/models/product_model.dart';
import 'package:fudops_app/models/staff_model.dart';
import 'package:fudops_app/services/audit_service.dart';
import 'package:fudops_app/services/menu_manager_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Audit palsu — mencatat panggilan log untuk diverifikasi bila perlu.
class _FakeAudit implements AuditApi {
  final List<Map<String, dynamic>> entries = [];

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
  }) async {
    entries.add({'actionType': actionType, 'metadata': metadata});
  }

  @override
  Future<List<ActivityLogModel>> getLogs({
    String? actionType,
    String? search,
    int limit = 100,
  }) async =>
      [];
}

/// Service palsu berbasis memori — tidak menyentuh Supabase.
class _FakeMenuService implements MenuManagerApi {
  _FakeMenuService({List<CategoryModel>? cats, List<ProductModel>? prods})
      : _cats = cats ?? [],
        _prods = prods ?? [];

  final List<CategoryModel> _cats;
  final List<ProductModel> _prods;
  bool throwOnLoad = false;
  int _nextCatId = 100;

  @override
  Future<List<CategoryModel>> getCategories(
      {bool includeInactive = true}) async {
    if (throwOnLoad) throw Exception('network down');
    return List.of(_cats);
  }

  @override
  Future<List<ProductModel>> getProducts(
      {bool includeInactive = true}) async {
    if (throwOnLoad) throw Exception('network down');
    return List.of(_prods);
  }

  @override
  Future<void> createCategory(
      {required String name, int sortOrder = 0}) async {
    _cats.add(CategoryModel(
        id: _nextCatId++, name: name, sortOrder: sortOrder));
  }

  @override
  Future<void> updateCategory(CategoryModel category) async {
    final i = _cats.indexWhere((c) => c.id == category.id);
    if (i >= 0) _cats[i] = category;
  }

  @override
  Future<void> setCategoryActive(
      {required int id, required bool active}) async {
    final i = _cats.indexWhere((c) => c.id == id);
    if (i >= 0) _cats[i] = _cats[i].copyWith(isActive: active);
  }

  @override
  Future<void> createProduct(ProductModel product) async {
    _prods.add(product);
  }

  @override
  Future<void> updateProduct(ProductModel product) async {
    final i = _prods.indexWhere((p) => p.id == product.id);
    if (i >= 0) _prods[i] = product;
  }

  @override
  Future<void> setProductAvailable(
      {required int id, required bool available}) async {
    final i = _prods.indexWhere((p) => p.id == id);
    if (i >= 0) _prods[i] = _prods[i].copyWith(isAvailable: available);
  }
}

StaffModel _staff(String role) =>
    StaffModel(id: 's1', name: 'Tester', pinCode: '111111', role: role);

ProductModel _p(int id, String name, {int? cat, bool available = true}) =>
    ProductModel(
      id: id,
      name: name,
      price: 25000,
      categoryId: cat,
      isAvailable: available,
    );

void main() {
  testWidgets('menampilkan daftar menu dan kategori', (tester) async {
    final fake = _FakeMenuService(
      cats: [CategoryModel(id: 1, name: 'Minuman', sortOrder: 1)],
      prods: [
        _p(1, 'Es Kopi', cat: 1),
        _p(2, 'Nasi Goreng', cat: 1),
      ],
    );

    await tester.pumpWidget(MaterialApp(
      home: MenuManagerScreen(
          staff: _staff('admin'), service: fake, auditService: _FakeAudit()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Manajemen Menu'), findsOneWidget);
    expect(find.text('Es Kopi'), findsOneWidget);
    expect(find.text('Nasi Goreng'), findsOneWidget);

    // Pindah ke tab kategori
    await tester.tap(find.text('Kategori'));
    await tester.pumpAndSettle();
    expect(find.text('Minuman'), findsWidgets);
  });

  testWidgets('kasir tidak melihat tombol tambah/edit', (tester) async {
    final fake = _FakeMenuService(
      cats: [CategoryModel(id: 1, name: 'Minuman', sortOrder: 1)],
      prods: [_p(1, 'Es Kopi', cat: 1)],
    );

    await tester.pumpWidget(MaterialApp(
      home: MenuManagerScreen(
          staff: _staff('cashier'), service: fake, auditService: _FakeAudit()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Tambah Menu'), findsNothing);
    expect(find.byIcon(Icons.edit_rounded), findsNothing);
  });

  testWidgets('admin bisa tambah kategori lewat dialog', (tester) async {
    final fake = _FakeMenuService();

    await tester.pumpWidget(MaterialApp(
      home: MenuManagerScreen(
          staff: _staff('admin'), service: fake, auditService: _FakeAudit()),
    ));
    await tester.pumpAndSettle();

    // Kosong → ada tombol tambah di tab menu, pindah ke tab kategori
    await tester.tap(find.text('Kategori'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tambah Kategori'));
    await tester.pumpAndSettle();

    // Isi dialog
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama Kategori'), 'Dessert');
    await tester.tap(find.text('Tambah'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(fake._cats.any((c) => c.name == 'Dessert'), true);

    // Habiskan sisa timer toast (3 dtk) supaya tidak ada pending timer.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('error load menampilkan tombol coba lagi', (tester) async {
    final fake = _FakeMenuService()..throwOnLoad = true;

    await tester.pumpWidget(MaterialApp(
      home: MenuManagerScreen(
          staff: _staff('admin'), service: fake, auditService: _FakeAudit()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Coba Lagi'), findsOneWidget);
  });
}
