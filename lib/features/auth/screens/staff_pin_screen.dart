import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_alert.dart';
import '../../../services/auth_service.dart';
import '../../../models/staff_model.dart';
import '../../pos/screens/pos_home_screen.dart';
import '../../kitchen/screens/kitchen_home_screen.dart';
import 'outlet_login_screen.dart';

class StaffPinScreen extends StatefulWidget {
  const StaffPinScreen({super.key});

  @override
  State<StaffPinScreen> createState() => _StaffPinScreenState();
}

class _StaffPinScreenState extends State<StaffPinScreen>
    with TickerProviderStateMixin {
  final _auth = AuthService();
  final _searchController = TextEditingController();
  List<StaffModel> _staffList = [];
  bool _loading = true;
  StaffModel? _selected;
  String _selectedRoleFilter = 'all';
  String _searchQuery = '';
  String _pin = '';
  String _error = '';
  String? _lockMessage; // pesan khusus saat akun terkunci perangkat lain
  late Timer _ticker;
  late DateTime _now;

  /// Device ID unik perangkat ini (di-generate sekali dan di-cache di shared_prefs).
  String? _deviceId;

  late final AnimationController _entranceController;
  late final AnimationController _shakeController;
  late final AnimationController _pulseController;
  late final AnimationController _profileFadeController;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _profileFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: 1.0,
    );

    _loadStaff();
    _initDeviceId();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  Future<void> _initDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString('device_id');
    if (id == null || id.isEmpty) {
      id = DateTime.now().millisecondsSinceEpoch.toRadixString(36) +
          math.Random().nextInt(999999).toString().padLeft(6, '0');
      await prefs.setString('device_id', id);
    }
    _deviceId = id;
  }

  Future<void> _loadStaff() async {
    try {
      final list = await _auth.getActiveStaff();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (!mounted) return;
      final isWide = MediaQuery.of(context).size.width >= 760;
      setState(() {
        _staffList = list;
        if (isWide && list.isNotEmpty && _selected == null) {
          _selected = list.first;
        }
      });
      _entranceController.forward(from: 0);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat daftar staf: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<StaffModel> get _filteredStaff {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _staffList.where((s) {
      final matchesRole =
          _selectedRoleFilter == 'all' || s.role == _selectedRoleFilter;
      final matchesQuery = q.isEmpty || s.name.toLowerCase().contains(q);
      return matchesRole && matchesQuery;
    }).toList();

    filtered.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return filtered;
  }

  void _selectStaff(StaffModel staff) {
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();
    setState(() {
      _selected = staff;
      _pin = '';
      _error = '';
    });
    _profileFadeController.forward(from: 0);
  }

  void _onDigit(String d) {
    if (_selected == null || _pin.length >= 6) return;
    HapticFeedback.lightImpact();
    final next = _pin + d;
    setState(() {
      _pin = next;
      _error = '';
    });
    if (next.length == 6) _verifyPin(next);
  }

  void _onClear() {
    HapticFeedback.selectionClick();
    setState(() {
      _pin = '';
      _error = '';
    });
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = '';
    });
  }

  Future<void> _verifyPin(String pin) async {
    final staff = _selected!;

    // Validasi device lock sebelum verifikasi PIN
    if (_deviceId == null) {
      setState(() => _error = 'ID perangkat belum siap, coba lagi.');
      return;
    }

    try {
      // Verifikasi PIN dengan cek single-device lock
      final verifiedStaff = await _auth.verifyPinWithDeviceCheck(
        staffId: staff.id,
        pin: pin,
        deviceId: _deviceId!,
      );

      // Kunci perangkat ini ke akun staf
      await _auth.lockDevice(staffId: verifiedStaff.id, deviceId: _deviceId!);

      HapticFeedback.mediumImpact();
      if (!mounted) return;
      final destination = verifiedStaff.role == 'kitchen'
          ? KitchenHomeScreen(staff: verifiedStaff)
          : PosHomeScreen(staff: verifiedStaff);
      Navigator.pushReplacement(context, AppTheme.fadeSlideRoute(destination));
    } on StaffSessionLockedException catch (e) {
      // Akun aktif di perangkat lain → alert modern
      HapticFeedback.heavyImpact();
      if (mounted) {
        await AppAlert.show(
          context: context,
          type: AppAlertType.error,
          title: 'Sesi Terkunci',
          message: e.message,
          confirmLabel: 'Mengerti',
          showActions: true,
        );
      }
      setState(() {
        _pin = '';
        _lockMessage = null;
      });
    } catch (e) {
      HapticFeedback.heavyImpact();
      _shakeController.forward(from: 0);
      setState(() {
        _error = 'PIN tidak cocok, silakan ulangi.';
        _lockMessage = null;
      });
      await Future.delayed(const Duration(milliseconds: 650));
      if (mounted) {
        setState(() {
          _pin = '';
          _error = '';
        });
      }
    }
  }

  Future<void> _handleSignOut() async {
    final ok = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup Dialog',
      barrierColor: const Color(0xFF0F172A).withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (ctx, _, _) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: AppTheme.danger.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.power_settings_new_rounded,
                          color: AppTheme.danger,
                          size: 30,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Putuskan Koneksi Outlet?',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Perangkat kasir/dapur ini akan keluar dari akun cabang.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: AppTheme.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppTheme.danger.withValues(alpha: 0.25),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              color: AppTheme.danger,
                              size: 20,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Anda perlu memasukkan ulang email & kata sandi cabang untuk mengaktifkan perangkat ini kembali.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Color(0xFF991B1B),
                                  height: 1.35,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Batal'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.danger,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => Navigator.pop(ctx, true),
                              icon: const Icon(Icons.logout_rounded, size: 18),
                              label: const Text('Keluar'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (_, anim, _, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.9, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );

    if (ok == true && mounted) {
      // Lepas kunci perangkat sebelum logout
      if (_deviceId != null && _selected != null) {
        try {
          await _auth.unlockDevice(
            staffId: _selected!.id,
            deviceId: _deviceId!,
          );
        } catch (_) {}
      }
      await _auth.signOut();
      if (mounted) {
        Navigator.of(context).pushReplacement(
          AppTheme.fadeSlideRoute(const OutletLoginScreen()),
        );
      }
    }
  }

  String _roleLabel(String role) {
    switch (role) {
      case 'admin':
        return 'Admin / Owner';
      case 'manager':
        return 'Manajer';
      case 'cashier':
        return 'Kasir';
      case 'kitchen':
        return 'Staf Dapur';
      default:
        return role;
    }
  }

  IconData _roleIcon(String role) {
    switch (role) {
      case 'admin':
        return Icons.verified_user_rounded;
      case 'manager':
        return Icons.workspace_premium_rounded;
      case 'cashier':
        return Icons.point_of_sale_rounded;
      case 'kitchen':
        return Icons.soup_kitchen_rounded;
      default:
        return Icons.person_rounded;
    }
  }

  Color _roleColor(String role) {
    switch (role) {
      case 'admin':
        return AppTheme.primary;
      case 'manager':
        return const Color(0xFF0284C7);
      case 'cashier':
        return AppTheme.success;
      case 'kitchen':
        return AppTheme.accent;
      default:
        return AppTheme.textSecondary;
    }
  }

  String get _greetingText {
    final hour = _now.hour;
    if (hour < 11) return 'Selamat Pagi';
    if (hour < 15) return 'Selamat Siang';
    if (hour < 18) return 'Selamat Sore';
    return 'Selamat Malam';
  }

  String get _clockText {
    final h = _now.hour.toString().padLeft(2, '0');
    final m = _now.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String get _dateText {
    const days = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
    ];
    final dayName = days[_now.weekday % 7];
    return '$dayName, ${_now.day} ${months[_now.month - 1]} ${_now.year}';
  }

  @override
  void dispose() {
    _ticker.cancel();
    _entranceController.dispose();
    _shakeController.dispose();
    _pulseController.dispose();
    _profileFadeController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 760;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Column(
        children: [
          _buildTopHeroBar(isWide),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : isWide
                    ? _buildTabletBody()
                    : _buildMobileBody(),
          ),
        ],
      ),
    );
  }

  /// Header Gradien Modern (Responsif HP & Tablet tanpa right overflow)
  Widget _buildTopHeroBar(bool isWide) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        isWide ? 28 : 16,
        MediaQuery.of(context).padding.top + 12,
        isWide ? 28 : 16,
        14,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.primary, AppTheme.primaryDark],
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x1F034694),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: isWide ? 42 : 38,
            height: isWide ? 42 : 38,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(11),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Image.asset(
              'assets/images/logo_fudops_no_text.png',
              errorBuilder: (_, _, _) => const Icon(
                Icons.restaurant_menu_rounded,
                color: AppTheme.primary,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Expanded mencegah teks tanggal mendorong tombol kanan keluar layar HP
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: isWide ? 20 : 18,
                      fontWeight: FontWeight.w800,
                    ),
                    children: const [
                      TextSpan(text: 'Fud', style: TextStyle(color: Colors.white)),
                      TextSpan(text: 'Ops', style: TextStyle(color: AppTheme.accent)),
                    ],
                  ),
                ),
                Text(
                  '$_greetingText • $_dateText',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isWide ? 12 : 11,
                    color: Colors.white.withValues(alpha: 0.78),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Jam Digital + Titik Pulse Oranye Live
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 14 : 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _pulseController,
                  builder: (_, _) {
                    final scale = 0.85 + (_pulseController.value * 0.35);
                    return Transform.scale(
                      scale: scale,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: AppTheme.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 6),
                Text(
                  _clockText,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isWide ? 15 : 13.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Tombol Keluar Outlet
          Material(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(11),
            child: InkWell(
              borderRadius: BorderRadius.circular(11),
              onTap: _handleSignOut,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 14 : 9,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.logout_rounded, size: 18, color: Colors.white),
                    if (isWide) ...[
                      const SizedBox(width: 6),
                      const Text(
                        'Outlet',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Tampilan Tablet / Landscape
  Widget _buildTabletBody() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pilih Akun Bertugas',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            'Cari atau ketuk nama Anda, lalu masukkan 6 digit PIN.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(width: 230, child: _buildSearchField()),
                  ],
                ),
                const SizedBox(height: 12),
                _buildRoleFilterBar(),
                const SizedBox(height: 12),
                Expanded(child: _buildStaffGrid(crossAxisCount: 2)),
              ],
            ),
          ),
          const SizedBox(width: 22),
          Expanded(
            flex: 5,
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: _selected == null
                  ? _buildEmptySelectionHint()
                  : _buildPinPadPanel(showBackButton: false),
            ),
          ),
        ],
      ),
    );
  }

  /// Tampilan HP Potret
  Widget _buildMobileBody() {
    return _selected == null
        ? Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pilih Akun Bertugas',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Cari atau ketuk nama Anda untuk lanjut mengisi PIN.',
                  style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 12),
                _buildSearchField(),
                const SizedBox(height: 10),
                _buildRoleFilterBar(),
                const SizedBox(height: 12),
                Expanded(child: _buildStaffGrid(crossAxisCount: 1)),
              ],
            ),
          )
        : Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: _buildPinPadPanel(showBackButton: true),
            ),
          );
  }

  /// Kolom Pencarian Nama Staf
  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: (val) => setState(() => _searchQuery = val),
      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        hintText: 'Cari nama staf...',
        hintStyle: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          color: AppTheme.textSecondary,
        ),
        filled: true,
        fillColor: AppTheme.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        prefixIcon: const Icon(
          Icons.search_rounded,
          size: 20,
          color: AppTheme.primary,
        ),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                color: AppTheme.textSecondary,
                tooltip: 'Hapus pencarian',
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
              )
            : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.primary, width: 1.6),
        ),
      ),
    );
  }

  /// Filter Pill Berdasarkan Jabatan
  Widget _buildRoleFilterBar() {
    final filters = [
      {'id': 'all', 'label': 'Semua (${_staffList.length})'},
      {'id': 'cashier', 'label': 'Kasir'},
      {'id': 'kitchen', 'label': 'Dapur'},
      {'id': 'manager', 'label': 'Manajer'},
      {'id': 'admin', 'label': 'Admin'},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((f) {
          final id = f['id']!;
          final active = _selectedRoleFilter == id;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(f['label']!),
              selected: active,
              showCheckmark: false,
              selectedColor: AppTheme.primary,
              backgroundColor: AppTheme.surface,
              labelStyle: TextStyle(
                color: active ? Colors.white : AppTheme.textSecondary,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                fontSize: 12.5,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: active ? AppTheme.primary : AppTheme.border,
                ),
              ),
              onSelected: (_) {
                HapticFeedback.selectionClick();
                setState(() => _selectedRoleFilter = id);
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  /// Grid Kartu Staf dengan Staggered Entrance Animation
  Widget _buildStaffGrid({required int crossAxisCount}) {
    final items = _filteredStaff;
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.person_search_rounded,
              size: 44,
              color: AppTheme.textSecondary.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 10),
            Text(
              _searchQuery.isNotEmpty
                  ? 'Nama "$_searchQuery" tidak ditemukan'
                  : 'Tidak ada staf pada kategori ini',
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (_searchQuery.isNotEmpty || _selectedRoleFilter != 'all')
              TextButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                    _selectedRoleFilter = 'all';
                  });
                },
                child: const Text('Tampilkan Semua Staf'),
              ),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 12),
      clipBehavior: Clip.hardEdge,
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: crossAxisCount == 2 ? 1.85 : 3.0,
      ),
      itemBuilder: (_, i) {
        final s = items[i];
        final isSelected = _selected?.id == s.id;
        final badgeColor = _roleColor(s.role);

        final start = (i * 0.05).clamp(0.0, 0.55);
        final end = (start + 0.45).clamp(0.0, 1.0);
        final itemAnim = CurvedAnimation(
          parent: _entranceController,
          curve: Interval(start, end, curve: Curves.easeOutCubic),
        );

        return FadeTransition(
          opacity: itemAnim,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.14),
              end: Offset.zero,
            ).animate(itemAnim),
            child: Container(
              decoration: BoxDecoration(
                color: isSelected
                    ? AppTheme.primary.withValues(alpha: 0.04)
                    : AppTheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? AppTheme.primary : Colors.transparent,
                  width: 2.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isSelected
                        ? AppTheme.primary.withValues(alpha: 0.18)
                        : const Color(0xFF0F172A).withValues(alpha: 0.045),
                    blurRadius: isSelected ? 18 : 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _selectStaff(s),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              badgeColor,
                              badgeColor.withValues(alpha: 0.75),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Center(
                          child: Text(
                            s.name.isNotEmpty ? s.name[0].toUpperCase() : '?',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.name,
                              maxLines: 2,
                              overflow: TextOverflow.visible,
                              style: const TextStyle(
                                fontSize: 14.5,
                                height: 1.2,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.11),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _roleIcon(s.role),
                                    size: 12,
                                    color: badgeColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      _roleLabel(s.role),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: badgeColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected
                              ? AppTheme.accent
                              : const Color(0xFFF1F5F9),
                        ),
                        child: Icon(
                          isSelected
                              ? Icons.check_rounded
                              : Icons.arrow_forward_ios_rounded,
                          size: isSelected ? 15 : 11,
                          color: isSelected
                              ? Colors.white
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptySelectionHint() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.touch_app_rounded,
                size: 46,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Pilih Kartu Staf di Kiri',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Ketuk nama Anda untuk memunculkan tombol PIN.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  /// Panel Numpad
  Widget _buildPinPadPanel({required bool showBackButton}) {
    final staff = _selected!;
    final badgeColor = _roleColor(staff.role);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompactHeight = constraints.maxHeight < 580;

        return Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: 24,
              vertical: isCompactHeight ? 12 : 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (showBackButton)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(() {
                        _selected = null;
                        _pin = '';
                        _error = '';
                      }),
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text('Ganti Staf'),
                    ),
                  ),

                // Kapsul Identitas Staf
                FadeTransition(
                  opacity: CurvedAnimation(
                    parent: _profileFadeController,
                    curve: Curves.easeOut,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: isCompactHeight ? 36 : 42,
                            height: isCompactHeight ? 36 : 42,
                            decoration: BoxDecoration(
                              color: badgeColor,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Text(
                                staff.name[0].toUpperCase(),
                                style: TextStyle(
                                  fontSize: isCompactHeight ? 16 : 18,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  staff.name,
                                  maxLines: 2,
                                  style: TextStyle(
                                    fontSize: isCompactHeight ? 15.5 : 17.5,
                                    height: 1.2,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Masukkan 6 digit PIN (${_roleLabel(staff.role)})',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(height: isCompactHeight ? 14 : 20),

                // Indikator 6 Titik PIN dengan Transform.scale & Shake saat Salah
                AnimatedBuilder(
                  animation: _shakeController,
                  builder: (context, child) {
                    final offset = _shakeController.isAnimating
                        ? math.sin(_shakeController.value * math.pi * 6) * 10
                        : 0.0;
                    return Transform.translate(offset: Offset(offset, 0), child: child);
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(6, (i) {
                      final filled = i < _pin.length;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        child: AnimatedScale(
                          scale: filled ? 1.25 : 1.0,
                          duration: const Duration(milliseconds: 160),
                          curve: Curves.easeOut,
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _error.isNotEmpty
                                  ? AppTheme.danger
                                  : filled
                                      ? AppTheme.accent
                                      : AppTheme.border,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),

                SizedBox(height: isCompactHeight ? 6 : 10),
                SizedBox(
                  height: 40,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 160),
                    opacity: _error.isNotEmpty ? 1.0 : 0.0,
                    child: Text(
                      _lockMessage ?? _error,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.danger,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: isCompactHeight ? 6 : 12),

                // Grid Numpad dengan Tombol Membal
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isCompactHeight ? 300 : 330,
                  ),
                  child: GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: isCompactHeight ? 1.65 : 1.45,
                    mainAxisSpacing: isCompactHeight ? 8 : 10,
                    crossAxisSpacing: isCompactHeight ? 10 : 12,
                    children: ['1', '2', '3', '4', '5', '6', '7', '8', '9', 'C', '0', '⌫']
                        .map((k) {
                      final isClear = k == 'C';
                      final isBack = k == '⌫';

                      return _AnimatedNumpadKey(
                        label: k,
                        isClear: isClear,
                        isBack: isBack,
                        isCompactHeight: isCompactHeight,
                        onTap: () {
                          if (isClear) {
                            _onClear();
                          } else if (isBack) {
                            _onBackspace();
                          } else {
                            _onDigit(k);
                          }
                        },
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Widget Tombol Numpad dengan Efek Tekan Membal
class _AnimatedNumpadKey extends StatefulWidget {
  final String label;
  final bool isClear;
  final bool isBack;
  final bool isCompactHeight;
  final VoidCallback onTap;

  const _AnimatedNumpadKey({
    required this.label,
    required this.isClear,
    required this.isBack,
    required this.isCompactHeight,
    required this.onTap,
  });

  @override
  State<_AnimatedNumpadKey> createState() => _AnimatedNumpadKeyState();
}

class _AnimatedNumpadKeyState extends State<_AnimatedNumpadKey> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.91 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: Container(
          decoration: BoxDecoration(
            color: widget.isClear
                ? AppTheme.danger.withValues(alpha: 0.1)
                : widget.isBack
                    ? AppTheme.background
                    : AppTheme.primary,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Center(
            child: widget.isBack
                ? const Icon(
                    Icons.backspace_outlined,
                    color: AppTheme.textPrimary,
                    size: 20,
                  )
                : Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: widget.isCompactHeight ? 20 : 22,
                      fontWeight: FontWeight.w800,
                      color: widget.isClear ? AppTheme.danger : Colors.white,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}