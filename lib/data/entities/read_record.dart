import 'package:json_annotation/json_annotation.dart';

part 'read_record.g.dart';

@JsonSerializable()
class ReadRecord {
  final String bookUrl;
  final int readTime;
  final int readChapter;
  final int readPage;

  const ReadRecord({
    required this.bookUrl,
    this.readTime = 0,
    this.readChapter = 0,
    this.readPage = 0,
  });

  factory ReadRecord.fromJson(Map<String, dynamic> json) => _$ReadRecordFromJson(json);

  Map<String, dynamic> toJson() => _$ReadRecordToJson(this);

  ReadRecord copyWith({
    String? bookUrl,
    int? readTime,
    int? readChapter,
    int? readPage,
  }) {
    return ReadRecord(
      bookUrl: bookUrl ?? this.bookUrl,
      readTime: readTime ?? this.readTime,
      readChapter: readChapter ?? this.readChapter,
      readPage: readPage ?? this.readPage,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReadRecord &&
          runtimeType == other.runtimeType &&
          bookUrl == other.bookUrl;

  @override
  int get hashCode => bookUrl.hashCode;

  @override
  String toString() => 'ReadRecord(bookUrl: $bookUrl, readChapter: $readChapter, readPage: $readPage)';
}