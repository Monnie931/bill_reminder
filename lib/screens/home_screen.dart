import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../database/database_helper.dart';
import '../models/bill.dart';
import '../services/notification_service.dart';
import '../services/session_service.dart';
import '../theme/app_theme.dart';
import 'bill_form_screen.dart';
import 'login_screen.dart';

enum _Status { paid, overdue, today, soon, upcoming }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int? _userId;
  String _name = '';
  BillFilter _filter = BillFilter.all;
  List<Bill> _all = [];
  bool _loading = true;

  static const _red = Color(0xFFE53935);
  static const _orange = Color(0xFFFB8C00);
  static const _green = Color(0xFF43A047);
  static const _teal = Color(0xFF00897B);

  static const _filterLabels = {
    BillFilter.all: 'All',
    BillFilter.thisMonth: 'This Month',
    BillFilter.thisYear: 'This Year',
    BillFilter.expired: 'Expired',
  };

  final _money = NumberFormat('#,##0');
  final _dateFmt = DateFormat('dd MMM yyyy');

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final id = await SessionService.getUserId();
    final name = await SessionService.getUserName();
    if (!mounted) return;
    setState(() {
      _userId = id;
      _name = name ?? '';
    });
    await _load();
  }

  Future<void> _load() async {
    if (_userId == null) return;
    final bills = await DatabaseHelper.instance.getBills(_userId!);
    if (!mounted) return;
    setState(() {
      _all = bills;
      _loading = false;
    });
  }

  // ---------- helpers ----------
  int _daysUntil(DateTime d) {
    final t = DateTime.now();
    return DateTime(d.year, d.month, d.day)
        .difference(DateTime(t.year, t.month, t.day))
        .inDays;
  }

  _Status _statusOf(Bill b) {
    if (b.isPaid) return _Status.paid;
    final days = _daysUntil(b.dueDate);
    if (days < 0) return _Status.overdue;
    if (days == 0) return _Status.today;
    if (days <= 3) return _Status.soon;
    return _Status.upcoming;
  }

  Color _statusColor(_Status s) {
    switch (s) {
      case _Status.paid:
        return _green;
      case _Status.overdue:
        return _red;
      case _Status.today:
      case _Status.soon:
        return _orange;
      case _Status.upcoming:
        return _teal;
    }
  }

  String _statusText(Bill b, _Status s) {
    final days = _daysUntil(b.dueDate);
    switch (s) {
      case _Status.paid:
        return 'Paid';
      case _Status.overdue:
        return 'Overdue by ${-days} day${-days == 1 ? '' : 's'}';
      case _Status.today:
        return 'Due today';
      case _Status.soon:
      case _Status.upcoming:
        return 'Due in $days day${days == 1 ? '' : 's'}';
    }
  }

  IconData _categoryIcon(String category) {
    if (category.contains('LUKU') || category.contains('Electricity')) {
      return Icons.bolt_rounded;
    }
    switch (category) {
      case 'Water':
        return Icons.water_drop_rounded;
      case 'Internet':
        return Icons.wifi_rounded;
      case 'TV Subscription':
        return Icons.tv_rounded;
      case 'Rent':
        return Icons.home_rounded;
      case 'School Fees':
        return Icons.school_rounded;
      default:
        return Icons.receipt_long_rounded;
    }
  }

  List<Bill> get _visible {
    final now = DateTime.now();
    switch (_filter) {
      case BillFilter.all:
        return _all;
      case BillFilter.thisMonth:
        return _all
            .where((b) => b.dueDate.year == now.year && b.dueDate.month == now.month)
            .toList();
      case BillFilter.thisYear:
        return _all.where((b) => b.dueDate.year == now.year).toList();
      case BillFilter.expired:
        return _all.where((b) => !b.isPaid && _daysUntil(b.dueDate) < 0).toList();
    }
  }

  // ---------- actions ----------
  Future<void> _openForm([Bill? bill]) async {
    if (_userId == null) return;
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => BillFormScreen(userId: _userId!, bill: bill),
      ),
    );
    if (changed == true) _load();
  }

  Future<void> _togglePaid(Bill b) async {
    await DatabaseHelper.instance.updateBill(Bill(
      id: b.id,
      userId: b.userId,
      title: b.title,
      category: b.category,
      amount: b.amount,
      dueDate: b.dueDate,
      frontImagePath: b.frontImagePath,
      backImagePath: b.backImagePath,
      reminderEnabled: b.reminderEnabled,
      isPaid: !b.isPaid,
    ));
    _load();
  }

  Future<bool> _confirmDelete(Bill b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete bill?'),
        content: Text('"${b.title}" will be removed permanently.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _logout() async {
    await SessionService.clearSession();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  // ---------- UI pieces ----------
  Widget _header() {
    final now = DateTime.now();
    final month = DateFormat('MMMM yyyy').format(now);

    double totalDue = 0;
    int overdue = 0, soon = 0, paidThisMonth = 0;
    for (final b in _all) {
      final inThisMonth = b.dueDate.year == now.year && b.dueDate.month == now.month;
      final days = _daysUntil(b.dueDate);
      if (!b.isPaid && inThisMonth) totalDue += b.amount;
      if (!b.isPaid && days < 0) overdue++;
      if (!b.isPaid && days >= 0 && days <= 7) soon++;
      if (b.isPaid && inThisMonth) paidThisMonth++;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
      decoration: const BoxDecoration(
        gradient: AppTheme.gradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Hello,',
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 14)),
                      Text(
                        _name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Test reminder',
                  icon: const Icon(Icons.notifications_active_outlined,
                      color: Colors.white),
                  onPressed: () async {
                    await NotificationService.instance.scheduleTestIn10Seconds();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content:
                              Text('Test reminder in 10 seconds. Press Home now.')),
                    );
                  },
                ),
                IconButton(
                  tooltip: 'Logout',
                  icon: const Icon(Icons.logout_rounded, color: Colors.white),
                  onPressed: _logout,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text('Total due this month  •  $month',
                style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85), fontSize: 13)),
            const SizedBox(height: 4),
            Text(
              'TZS ${_money.format(totalDue)}',
              style: const TextStyle(
                  color: Colors.white, fontSize: 34, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  _stat('$overdue', 'Overdue'),
                  _divider(),
                  _stat('$soon', 'Due in 7 days'),
                  _divider(),
                  _stat('$paidThisMonth', 'Paid this month'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              style: const TextStyle(
                  color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85), fontSize: 11)),
        ],
      ),
    );
  }

  Widget _divider() => Container(width: 1, height: 30, color: Colors.white30);

  Widget _billCard(Bill b) {
    final status = _statusOf(b);
    final color = _statusColor(status);

    return Dismissible(
      key: ValueKey(b.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(b),
      onDismissed: (_) async {
        setState(() => _all.removeWhere((x) => x.id == b.id));
        await DatabaseHelper.instance.deleteBill(b.id!);
      },
      background: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.only(right: 24),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: _red,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(Icons.delete_rounded, color: Colors.white),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openForm(b),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 6, color: color),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: color.withValues(alpha: 0.18),
                          child: Icon(
                            b.isPaid ? Icons.check_rounded : _categoryIcon(b.category),
                            color: color,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                b.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  decoration:
                                      b.isPaid ? TextDecoration.lineThrough : null,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${b.category}  •  ${_dateFmt.format(b.dueDate)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context).colorScheme.outline,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  _statusText(b, status),
                                  style: TextStyle(
                                    color: color,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'TZS ${_money.format(b.amount)}',
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                            Checkbox(
                              value: b.isPaid,
                              activeColor: _green,
                              visualDensity: VisualDensity.compact,
                              onChanged: (_) => _togglePaid(b),
                            ),
                            Text(
                              b.isPaid ? 'Paid' : 'Mark paid',
                              style: TextStyle(
                                fontSize: 10,
                                color: Theme.of(context).colorScheme.outline,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      children: [
        const SizedBox(height: 70),
        Icon(Icons.inbox_rounded, size: 72, color: scheme.outlineVariant),
        const SizedBox(height: 12),
        Text(
          'No bills here yet.\nTap "Add bill" to create one.',
          textAlign: TextAlign.center,
          style: TextStyle(color: scheme.outline, fontSize: 15),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bills = _visible;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add bill'),
      ),
      body: Column(
        children: [
          _header(),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: BillFilter.values.map((f) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                  child: ChoiceChip(
                    label: Text(_filterLabels[f]!),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: bills.isEmpty
                        ? _emptyState()
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                            itemCount: bills.length,
                            itemBuilder: (context, i) => _billCard(bills[i]),
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}