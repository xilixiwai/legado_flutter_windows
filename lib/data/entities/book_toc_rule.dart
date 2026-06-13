class BookTocRule {
  final String bookUrl;
  final String name;
  final String? rule;
  final bool isEnabled;

  const BookTocRule({
    required this.bookUrl,
    required this.name,
    this.rule,
    this.isEnabled = true,
  });

  BookTocRule copyWith({
    String? bookUrl,
    String? name,
    String? rule,
    bool? isEnabled,
  }) {
    return BookTocRule(
      bookUrl: bookUrl ?? this.bookUrl,
      name: name ?? this.name,
      rule: rule ?? this.rule,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }

  Map<String, dynamic> toMap() => {
        'book_url': bookUrl,
        'name': name,
        'rule': rule,
        'is_enabled': isEnabled ? 1 : 0,
      };

  factory BookTocRule.fromMap(Map<String, dynamic> map) => BookTocRule(
        bookUrl: map['book_url'] as String,
        name: map['name'] as String,
        rule: map['rule'] as String?,
        isEnabled: (map['is_enabled'] as int) == 1,
      );

  @override
  String toString() => 'BookTocRule(bookUrl: $bookUrl, name: $name, isEnabled: $isEnabled)';
}
