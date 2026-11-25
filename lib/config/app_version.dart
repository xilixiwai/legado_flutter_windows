/// 应用发布版本信息。
///
/// 修改版本时必须同步更新 `pubspec.yaml` 的 `version` 字段，并运行
/// `test/config/app_version_test.dart`，确保打包版本和界面展示版本一致。
abstract final class AppVersion {
  static const String semanticVersion = '1.0.143';
  static const int buildNumber = 239;
  static const String releaseChannel = 'Stable';

  static const String fullVersion = '$semanticVersion+$buildNumber';
  static const String displayVersion = '$fullVersion ($releaseChannel)';
}
