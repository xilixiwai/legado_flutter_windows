import 'package:drift/drift.dart';

/// Counts only cache work, excluding schema setup and unrelated tables.
class CacheSqlProbe extends QueryInterceptor {
  bool recording = false;
  int selects = 0;
  int updates = 0;
  int deletes = 0;
  int transactions = 0;
  int maxVariables = 0;
  final returnedColumns = <String>{};
  final selectStatements = <String>[];
  Future<void> Function(QueryExecutor executor, List<Object?> arguments)?
  beforeCacheSelect;

  static final _cacheTable = RegExp(
    r'\b(?:FROM|UPDATE)\s+"?caches"?\b',
    caseSensitive: false,
  );

  void reset() {
    recording = true;
    selects = updates = deletes = transactions = maxVariables = 0;
    returnedColumns.clear();
    selectStatements.clear();
  }

  void _variables(List<Object?> args) {
    if (args.length > maxVariables) maxVariables = args.length;
  }

  @override
  TransactionExecutor beginTransaction(QueryExecutor parent) {
    if (recording) transactions++;
    return super.beginTransaction(parent);
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    final tracked = recording && _cacheTable.hasMatch(statement);
    if (tracked) {
      selects++;
      _variables(args);
      selectStatements.add(statement);
      await beforeCacheSelect?.call(executor, args);
    }
    final rows = await super.runSelect(executor, statement, args);
    if (tracked) {
      for (final row in rows) {
        returnedColumns.addAll(row.keys);
      }
    }
    return rows;
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (recording && _cacheTable.hasMatch(statement)) {
      updates++;
      _variables(args);
    }
    return super.runUpdate(executor, statement, args);
  }

  @override
  Future<int> runDelete(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (recording && _cacheTable.hasMatch(statement)) {
      deletes++;
      _variables(args);
    }
    return super.runDelete(executor, statement, args);
  }
}
