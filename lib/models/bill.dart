class Bill {
  final int? id;
  final int userId;
  final String title;
  final String category;      // LUKU, Water, Rent, School fees...
  final double amount;
  final DateTime dueDate;
  final String? frontImagePath;
  final String? backImagePath;
  final bool reminderEnabled;
  final bool isPaid;

  Bill({
    this.id,
    required this.userId,
    required this.title,
    required this.category,
    required this.amount,
    required this.dueDate,
    this.frontImagePath,
    this.backImagePath,
    this.reminderEnabled = true,
    this.isPaid = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'category': category,
        'amount': amount,
        'due_date': dueDate.toIso8601String(),
        'front_image': frontImagePath,
        'back_image': backImagePath,
        'reminder_enabled': reminderEnabled ? 1 : 0,
        'is_paid': isPaid ? 1 : 0,
      };

  factory Bill.fromMap(Map<String, dynamic> m) => Bill(
        id: m['id'] as int?,
        userId: m['user_id'] as int,
        title: m['title'] as String,
        category: m['category'] as String,
        amount: (m['amount'] as num).toDouble(),
        dueDate: DateTime.parse(m['due_date'] as String),
        frontImagePath: m['front_image'] as String?,
        backImagePath: m['back_image'] as String?,
        reminderEnabled: m['reminder_enabled'] == 1,
        isPaid: m['is_paid'] == 1,
      );
}