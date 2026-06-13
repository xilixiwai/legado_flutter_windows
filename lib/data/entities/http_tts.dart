import 'package:json_annotation/json_annotation.dart';

part 'http_tts.g.dart';

@JsonSerializable()
class HttpTts {
  final String name;
  final String url;
  final String? contentType;
  final String? body;
  final int lastUpdateTime;
  final bool enabled;
  final String? variable;

  const HttpTts({
    required this.name,
    this.url = '',
    this.contentType,
    this.body,
    this.lastUpdateTime = 0,
    this.enabled = true,
    this.variable,
  });

  factory HttpTts.fromJson(Map<String, dynamic> json) => _$HttpTtsFromJson(json);

  Map<String, dynamic> toJson() => _$HttpTtsToJson(this);

  HttpTts copyWith({
    String? name,
    String? url,
    String? contentType,
    String? body,
    int? lastUpdateTime,
    bool? enabled,
    String? variable,
  }) {
    return HttpTts(
      name: name ?? this.name,
      url: url ?? this.url,
      contentType: contentType ?? this.contentType,
      body: body ?? this.body,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      enabled: enabled ?? this.enabled,
      variable: variable ?? this.variable,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HttpTts &&
          runtimeType == other.runtimeType &&
          name == other.name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'HttpTts(name: $name, url: $url)';
}
