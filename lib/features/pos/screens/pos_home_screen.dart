import 'package:flutter/material.dart';
import '../../../models/staff_model.dart';
import '../../../models/shift_model.dart';
import '../../../services/shift_service.dart';
import '../../../core/utils/currency_helper.dart';
import '../../auth/screens/staff_pin_screen.dart';
import '../widgets/open_shift_dialog.dart';

class PosHomeScreen extends StatefulWidget {
  final StaffModel staff;
  const PosHomeScreen({super.key, required this.staff});

  @override
  State<PosHomeScreen> createState() => _PosHomeScreenState();
}

class _PosHomeScreenState extends State<PosHomeScreen> {
  ShiftModel? _activeShift;
  bool _loading = true;
  final _shiftService = ShiftService();

  Future<void> _loadShift() async {
    setState(() => _loading = true);
    try {
      final shifts = await _shiftService.getOpenShift();
      setState(() {
        _activeShift = shifts.isNotEmpty ? shifts.first : null;
      });
      if (!mounted) return;
      if (shifts.isEmpty) {
        await _showOpenShiftDialog();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal memuat shift: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showOpenShiftDialog() async {
    if (!mounted) return;
    final result = await showDialog<ShiftModel>(
      context: context,
      barrierDismissible: false,
      builder: (_) => OpenShiftDialog(staff: widget.staff),
    );
    if (result != null && mounted) {
      setState(() => _activeShift = result);
    } else if (!mounted) {
      return;
    } else {
      if (mounted) _goBack();
    }
  }

  void _goBack() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => StaffPinScreen()),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadShift();
  }

  String get _shiftTimeStr {
    if (_activeShift == null) return '';
    final t = _activeShift!.openedAt;
    return '${t.day}/${t.month}/${t.year} ${t.hour.toString().padLeft(2,'0')}:${t.minute.toString().padLeft(2,'0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.restaurant, size: 24),
            SizedBox(width: 8),
            Text('FudOps POS'),
            SizedBox(width: 12),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('${widget.staff.name} • ${widget.staff.role.toUpperCase()}', style: TextStyle(fontSize: 12, color: Colors.green.shade900)),
            ),
            if (_activeShift != null)
              Padding(
                padding: EdgeInsets.only(left: 8),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Color(0xFF034694).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Kasir: ${CurrencyHelper.formatIDR(_activeShift!.openingCash)} • $_shiftTimeStr',
                    style: TextStyle(fontSize: 11, color: Color(0xFF034694)),
                  ),
                ),
              ),
          ],
        ),
        actions: [
          IconButton(icon: Icon(Icons.lock), onPressed: _goBack, tooltip: 'Lock / Ganti Kasir'),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator())
          : Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Status Aktif', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          SizedBox(height: 8),
                          Text('Staf: ${widget.staff.name} (${widget.staff.role})'),
                          SizedBox(height: 4),
                          if (_activeShift != null)
                            Column(
                              children: [
                                Text('Shift aktif sejak: $_shiftTimeStr'),
                                SizedBox(height: 4),
                                Text('Modal kasir awal: ${CurrencyHelper.formatIDR(_activeShift!.openingCash)}'),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Center(
                        child: Text(
                          'FudOps POS Workspace\nReady for Sprint 2',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}