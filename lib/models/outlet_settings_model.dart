class OutletSettingsModel {
  final String id;
  final String? outletId;
  final String outletName;
  final String? address;
  final String? phone;
  final num taxPercentage;
  final num serviceChargePercentage;
  final bool isTaxInclusive;
  final int qrSessionDurationMinutes;
  final String? qrisImageUrl;
  final String? receiptFooterText;
  final String? guestWelcomeText;
  final DateTime? updatedAt;

  OutletSettingsModel({
    this.id = 'default',
    this.outletId,
    this.outletName = 'FudOps Outlet',
    this.address,
    this.phone,
    this.taxPercentage = 10,
    this.serviceChargePercentage = 0,
    this.isTaxInclusive = false,
    this.qrSessionDurationMinutes = 120,
    this.qrisImageUrl,
    this.receiptFooterText,
    this.guestWelcomeText,
    this.updatedAt,
  });

  /// Nilai default jika baris outlet_settings belum ada di DB.
  factory OutletSettingsModel.defaults() => OutletSettingsModel();

  factory OutletSettingsModel.fromMap(Map<String, dynamic> map) {
    return OutletSettingsModel(
      id: map['id']?.toString() ?? 'default',
      outletId: map['outlet_id']?.toString(),
      outletName: (map['outlet_name'] as String?) ?? 'FudOps Outlet',
      address: map['address'] as String?,
      phone: map['phone'] as String?,
      taxPercentage: (map['tax_percentage'] as num?) ?? 10,
      serviceChargePercentage:
          (map['service_charge_percentage'] as num?) ?? 0,
      isTaxInclusive: (map['is_tax_inclusive'] as bool?) ?? false,
      qrSessionDurationMinutes:
          (map['qr_session_duration_minutes'] as int?) ?? 120,
      qrisImageUrl: map['qris_image_url'] as String?,
      receiptFooterText: map['receipt_footer_text'] as String?,
      guestWelcomeText: map['guest_welcome_text'] as String?,
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toMap() => {
        'outlet_id': outletId,
        'outlet_name': outletName,
        'address': address,
        'phone': phone,
        'tax_percentage': taxPercentage,
        'service_charge_percentage': serviceChargePercentage,
        'is_tax_inclusive': isTaxInclusive,
        'qr_session_duration_minutes': qrSessionDurationMinutes,
        'qris_image_url': qrisImageUrl,
        'receipt_footer_text': receiptFooterText,
        'guest_welcome_text': guestWelcomeText,
      };

  OutletSettingsModel copyWith({
    String? id,
    String? outletId,
    String? outletName,
    String? address,
    String? phone,
    num? taxPercentage,
    num? serviceChargePercentage,
    bool? isTaxInclusive,
    int? qrSessionDurationMinutes,
    String? qrisImageUrl,
    String? receiptFooterText,
    String? guestWelcomeText,
    DateTime? updatedAt,
  }) {
    return OutletSettingsModel(
      id: id ?? this.id,
      outletId: outletId ?? this.outletId,
      outletName: outletName ?? this.outletName,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      taxPercentage: taxPercentage ?? this.taxPercentage,
      serviceChargePercentage:
          serviceChargePercentage ?? this.serviceChargePercentage,
      isTaxInclusive: isTaxInclusive ?? this.isTaxInclusive,
      qrSessionDurationMinutes:
          qrSessionDurationMinutes ?? this.qrSessionDurationMinutes,
      qrisImageUrl: qrisImageUrl ?? this.qrisImageUrl,
      receiptFooterText: receiptFooterText ?? this.receiptFooterText,
      guestWelcomeText: guestWelcomeText ?? this.guestWelcomeText,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
