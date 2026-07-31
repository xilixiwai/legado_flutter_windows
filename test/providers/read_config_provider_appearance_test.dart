import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('应用外观默认使用安静书房', () async {
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);

    await provider.load();

    expect(provider.appVisualProfile, AppTheme.defaultProfile);
  });

  test('应用外观选择会持久化并在重启后恢复', () async {
    final provider = ReadConfigProvider();
    await provider.load();

    await provider.setAppVisualProfile(AppVisualProfile.precisionLibrary);

    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString('app_visual_profile'),
      AppVisualProfile.precisionLibrary.name,
    );

    final restoredProvider = ReadConfigProvider();
    await restoredProvider.load();
    addTearDown(provider.dispose);
    addTearDown(restoredProvider.dispose);

    expect(
      restoredProvider.appVisualProfile,
      AppVisualProfile.precisionLibrary,
    );
  });

  test('无法识别的外观配置安全回退到默认方案', () async {
    SharedPreferences.setMockInitialValues({
      'app_visual_profile': 'removed-profile',
    });
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);

    await provider.load();

    expect(provider.appVisualProfile, AppTheme.defaultProfile);
  });
}
