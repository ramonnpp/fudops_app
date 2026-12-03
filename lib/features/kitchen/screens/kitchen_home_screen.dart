import 'package:flutter/material.dart';
import '../../../models/staff_model.dart';
import '../../auth/screens/staff_pin_screen.dart';

class KitchenHomeScreen extends StatefulWidget {
  final StaffModel staff;
  const KitchenHomeScreen({super.key, required this.staff});

  @override
  State<KitchenHomeScreen> createState() => _KitchenHomeScreenState();
}

class _KitchenHomeScreenState extends State<KitchenHomeScreen> {
  void _goBack() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => StaffPinScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(0xFF1A1A2E),
        foregroundColor: Colors.white,
        title: Row(
          children: [
            Icon(Icons.kitchen, size: 24),
            SizedBox(width: 8),
            Text('KDS - ${widget.staff.name}'),
          ],
        ),
        actions: [
          IconButton(icon: Icon(Icons.lock), onPressed: _goBack, tooltip: 'Ganti Staf'),
        ],
      ),
      body: Container(
        color: Color(0xFF1A1A2E),
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Card(
                color: Color(0xFF16213E),
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.kitchen, size: 64, color: Colors.orange),
                        SizedBox(height: 16),
                        Text(
                          'Waiting for Kitchen Orders',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        SizedBox(height: 8),
                        Text('Ready for Sprint 4', style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}