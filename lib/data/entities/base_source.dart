abstract class BaseSource {
  String get sourceUrl;
  String get sourceName;
  String? get sourceGroup;
  int get customOrder;
  bool get enabled;
  String? get concurrentRate;
  String? get header;
  String? get loginUrl;
  String? get variable;
  int get lastUpdateTime;
}