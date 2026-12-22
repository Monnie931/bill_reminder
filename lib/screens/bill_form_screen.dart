import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../database/database_helper.dart';
import '../models/bill.dart';
import '../services/image_service.dart';

const billCategories = [
  'Electricity (LUKU)',
  'Water',
  'Internet',
  'TV Subscription',
  'Rent',
  'School Fees',
  'Other',
];

class BillFormScreen extends StatefulWidget {
  final int userId;
  final Bill? bill; // null = add, not null = edit
  const BillFormScreen({super.key, required this.userId, this.bill});

  @override
  State<BillFormScreen> createState() => _BillFormScreenState();
}

class _BillFormScreenState extends State<BillFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late String _category;
  late DateTime _dueDate;
  String? _frontPath;
  String? _backPath;
  late bool _reminder;
  bool _saving = false;

  bool get _isEdit => widget.bill != null;

  @override
  void initState() {
    super.initState();
    final b = widget.bill;
    _titleCtrl = TextEditingController(text: b?.title ?? '');
    _amountCtrl = TextEditingController(
        text: b == null ? '' : b.amount.toStringAsFixed(0));
    _category = b?.category ?? billCategories.first;
    _dueDate = b?.dueDate ?? DateTime.now().add(const Duration(days: 7));
    _frontPath = b?.frontImagePath;
    _backPath = b?.backImagePath;
    _reminder = b?.reminderEnabled ?? true;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _pickImage({required bool front}) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final path = await ImageService.pickAndSave(source);
    if (path == null || !mounted) return;
    setState(() {
      if (front) {
        _frontPath = path;
      } else {
        _backPath = path;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final bill = Bill(
      id: widget.bill?.id,
      userId: widget.userId,
      title: _titleCtrl.text.trim(),
      category: _category,
      amount: double.parse(_amountCtrl.text.replaceAll(',', '')),
      dueDate: DateTime(_dueDate.year, _dueDate.month, _dueDate.day, 9),
      frontImagePath: _frontPath,
      backImagePath: _backPath,
      reminderEnabled: _reminder,
      isPaid: widget.bill?.isPaid ?? false,
    );

    if (_isEdit) {
      await DatabaseHelper.instance.updateBill(bill);
    } else {
      await DatabaseHelper.instance.addBill(bill);
    }

    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Bill' : 'Add Bill')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Bill name (e.g. TANESCO March)',
                    prefixIcon: Icon(Icons.receipt_long),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Enter a bill name' : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    prefixIcon: Icon(Icons.category),
                    border: OutlineInputBorder(),
                  ),
                  items: billCategories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setState(() => _category = v ?? _category),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Amount (TZS)',
                    prefixIcon: Icon(Icons.payments),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').replaceAll(',', ''));
                    if (n == null || n <= 0) return 'Enter a valid amount';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                InkWell(
                  onTap: _pickDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Due date',
                      prefixIcon: Icon(Icons.event),
                      border: OutlineInputBorder(),
                    ),
                    child: Text(DateFormat('EEE, dd MMM yyyy').format(_dueDate)),
                  ),
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Remind me before due date'),
                  value: _reminder,
                  onChanged: (v) => setState(() => _reminder = v),
                ),
                const SizedBox(height: 8),
                Text('Bill photos', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _ImageBox(
                        label: 'Front',
                        path: _frontPath,
                        onTap: () => _pickImage(front: true),
                        onRemove: () => setState(() => _frontPath = null),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ImageBox(
                        label: 'Back',
                        path: _backPath,
                        onTap: () => _pickImage(front: false),
                        onRemove: () => setState(() => _backPath = null),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_isEdit ? 'Save changes' : 'Add bill'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ImageBox extends StatelessWidget {
  final String label;
  final String? path;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _ImageBox({
    required this.label,
    required this.path,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 3 / 4,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: scheme.outline),
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child: path == null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_a_photo, color: scheme.primary, size: 32),
                    const SizedBox(height: 8),
                    Text(label),
                  ],
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(File(path!), fit: BoxFit.cover),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: Colors.black54,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          iconSize: 18,
                          color: Colors.white,
                          icon: const Icon(Icons.close),
                          onPressed: onRemove,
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