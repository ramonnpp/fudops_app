class StaffModel {
  final String id;
  final String name;
  final String pinCode;
  final String role;
  final bool isActive;

  StaffModel({
    required this.id,
    required this.name,
    required this.pinCode,
    required this.role,
    this.isActive = true,
  });

  factory StaffModel.fromMap(Map<String, dynamic> map) {
    return StaffModel(
      id: map['id'] as String,
      name: map['name'] as String,
      pinCode: map['pin_code'] as String,
      role: map['role'] as String,
      isActive: map['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'pin_code': pinCode,
        'role': role,
        'is_active': isActive,
      };

  StaffModel copyWith({
    String? id,
    String? name,
    String? pinCode,
    String? role,
    bool? isActive,
  }) {
    return StaffModel(
      id: id ?? this.id,
      name: name ?? this.name,
      pinCode: pinCode ?? this.pinCode,
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
    );
  }
}