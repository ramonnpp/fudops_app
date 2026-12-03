import 'dart:async';
import 'package:flutter/material.dart';
import '../../../services/auth_service.dart';
import '../../../models/staff_model.dart';
import '../../pos/screens/pos_home_screen.dart';
import '../../kitchen/screens/kitchen_home_screen.dart';

class StaffPinScreen extends StatefulWidget {
  const StaffPinScreen({super.key});

  @override
  State<StaffPinScreen> createState() => _StaffPinScreenState();
}

class _StaffPinScreenState extends State<StaffPinScreen> {
  final _auth = AuthService();
  List<StaffModel> _staffList = [];
  bool _loading = true;
  StaffModel? _selected;
  String _pin = '';
  String _error = '';
  late Timer _ticker;

  @override
  void initState() {
    super.initState();
    _loadStaff();
    _ticker = Timer.periodic(Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _loadStaff() async {
    try {
      final list = await _auth.getActiveStaff();
      if (!mounted) return;
      setState(() => _staffList = list);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onDigit(String d) {
    if (_selected == null || _pin.length >= 6) return;
    final next = _pin + d;
    setState(() => _pin = next);
    if (next.length == 6) _verifyPin(next);
  }

  void _onClear() {
    setState(() => _pin = '');
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _verifyPin(String pin) async {
    final staff = _selected!;
    if (pin == staff.pinCode) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => staff.role == 'kitchen'
              ? KitchenHomeScreen(staff: staff)
              : PosHomeScreen(staff: staff),
        ),
      );
    } else {
      setState(() => _error = 'PIN salah');
      await Future.delayed(Duration(milliseconds: 500));
      if (mounted) {
        setState(() {
          _pin = '';
          _error = '';
        });
      }
    }
  }

  Future<void> _handleSignOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Deactivate Outlet'),
        content: Text('Yakin ingin logout outlet?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: Text('Logout')),
        ],
      ),
    );
    if (ok == true && mounted) {
      await _auth.signOut();
      if (mounted) Navigator.of(context).pushReplacementNamed('/');
    }
  }

  Color roleColor(String role) {
    switch (role) {
      case 'admin': return Colors.red;
      case 'manager': return Colors.blue;
      case 'cashier': return Colors.green;
      case 'kitchen': return Colors.orange;
      default: return Colors.grey;
    }
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: Icon(Icons.restaurant),
        title: Text('FudOps'),
        actions: [
          IconButton(icon: Icon(Icons.logout), onPressed: _handleSignOut),
        ],
        automaticallyImplyLeading: false,
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator())
          : Row(
              children: [
                Expanded(
                  flex: 1,
                  child: ListView.builder(
                    padding: EdgeInsets.all(16),
                    itemCount: _staffList.length,
                    itemBuilder: (_, i) {
                      final s = _staffList[i];
                      final selected = _selected?.id == s.id;
                      return Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _selected = s;
                            _pin = '';
                            _error = '';
                          }),
                          child: Card(
                            elevation: selected ? 4 : 1,
                            color: selected ? Color(0xFFE3F2FD) : null,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: selected ? BorderSide(color: Color(0xFF034694), width: 2) : BorderSide.none,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 28,
                                    backgroundColor: roleColor(s.role),
                                    child: Text(
                                      s.name[0],
                                      style: TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(s.name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                                        SizedBox(height: 4),
                                        Container(
                                          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: roleColor(s.role),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Text(s.role.toUpperCase(), style: TextStyle(fontSize: 10, color: Colors.white)),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                VerticalDivider(width: 1),
                Expanded(
                  flex: 1,
                  child: _selected == null
                      ? Center(child: Text('Pilih staf untuk login', style: TextStyle(color: Colors.grey)))
                      : Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('Masukkan PIN untuk', style: TextStyle(color: Colors.grey)),
                              Text(_selected!.name, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                              SizedBox(height: 24),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(6, (i) => Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  child: Container(
                                    width: 16, height: 16,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: i < _pin.length ? Color(0xFFFF8000) : Colors.grey.shade300,
                                    ),
                                  ),
                                )),
                              ),
                              if (_error.isNotEmpty)
                                Padding(
                                  padding: EdgeInsets.only(top: 8),
                                  child: Text(_error, style: TextStyle(color: Colors.red)),
                                ),
                              SizedBox(height: 32),
                              _buildNumpad(),
                            ],
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildNumpad() {
    final keys = ['1','2','3','4','5','6','7','8','9','C','0','⌫'];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      childAspectRatio: 1.5,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      children: keys.map((k) {
        final isSpecial = k == 'C' || k == '⌫';
        return Material(
          color: isSpecial ? Colors.grey.shade200 : Color(0xFF034694),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              if (k == 'C') {
                _onClear();
              } else if (k == '⌫') {
                _onBackspace();
              } else {
                _onDigit(k);
              }
            },
            child: Center(
              child: Text(k, style: TextStyle(fontSize: 24, color: isSpecial ? Colors.black : Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
        );
      }).toList(),
    );
  }
}