import 'dart:io';
import 'local_book_result.dart';

abstract class BookFileParser {
  List<String> get supportedExtensions;

  bool canParse(String filePath) {
    final ext = _getExtension(filePath).toLowerCase();
    return supportedExtensions.contains(ext);
  }

  Future<LocalBookResult> parse(File file);

  String _getExtension(String filePath) {
    final lastDot = filePath.lastIndexOf('.');
    if (lastDot == -1) return '';
    return filePath.substring(lastDot);
  }
}
