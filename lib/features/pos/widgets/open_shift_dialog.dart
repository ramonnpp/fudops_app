import 'package:flutter/material.dart';
import '../../../services/shift_service.dart';
import '../../../models/staff_model.dart';

class OpenShiftDialog extends StatefulWidget {
  final StaffModel staff;
  const OpenShiftDialog({super.key, required this.staff});

  @override
  State<OpenShiftDialog> createState() => _OpenShiftDialogState();
}

class _OpenShiftDialogState extends State<OpenShiftDialog> {
  final _formKey = GlobalKey<FormState>();
  final _cashController = TextEditingController();
  late List<_PresetChip> _presets;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _presets = [
      _PresetChip(label: 'Rp 0', value: 0),
      _PresetChip(label: 'Rp 200.000', value: 200000),
      _PresetChip(label: 'Rp 500.000', value: 500000),
      _PresetChip(label: 'Rp 1.000.000', value: 1000000),
    ];
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _loading = true; _error = null; });
    try {
      final amount = double.tryParse(_cashController.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      final shift = await ShiftService().createShift(cashierId: widget.staff.id, openingCash: amount);
      if (mounted) Navigator.pop(context, shift);
    } catch (e) {
      setState(() => _error = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _handleSwitchStaff(BuildContext ctx) {
    Navigator.pop(ctx);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Buka Kasir (Open Shift)'),
      content: SizedBox(
        width: 360,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Staf: ${widget.staff.name}', style: TextStyle(color: Colors.grey)),
              SizedBox(height: 16),
              TextFormField(
                controller: _cashController,
                decoration: InputDecoration(
                  labelText: 'Modal Awal Laci Kasir',
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
                keyboardType: TextInputType.number,
                validator: (v) => v == null || v.trim().isEmpty ? 'Isi modal kasir' : null,
              ),
              SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _presets.map((p) => ChoiceChip(
                  label: Text(p.label),
                  selected: false,
                  onSelected: (_) {
                    _cashController.text = p.value.toString();
                  },
                )).toList(),
              ),
              if (_error != null)
                Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(_error!, style: TextStyle(color: Colors.red, fontSize: 12)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => _handleSwitchStaff(context), child: Text('Ganti Staf')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Color(0xFFFF8000)),
          onPressed: _loading ? null : _handleSubmit,
          child: _loading
              ? SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text('Mulai Shift Kasir'),
        ),
      ],
    );
  }
}

class _PresetChip {
  final String label;
  final num value;
  _PresetChip({required this.label, required this.value});
}