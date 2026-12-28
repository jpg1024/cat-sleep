import 'dart:io';

import 'package:cat_sleep/models/task_config.dart';
import 'package:cat_sleep/widgets/system_settings_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
const _windowsChannel = MethodChannel('cat_sleep/windows');

void main() {
  late List<String> invokedMethods;
  late Directory tempDir;
  late String shortcutPath;
  bool shortcutExists;

  setUp(() async {
    invokedMethods = <String>[];
    shortcutExists = true;
    shortcutPath = r'C:\Users\test\Desktop\猫猫睡觉.lnk';
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = await Directory.systemTemp.createTemp('catsleep_sst_test');
    await Directory('${tempDir.path}/CatSleep').create(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        return tempDir.path;
      }
      return null;
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_windowsChannel, (call) async {
      invokedMethods.add(call.method);
      switch (call.method) {
        case 'hasStartupShortcut':
          return false;
        case 'getDesktopShortcutInfo':
          return {'path': shortcutPath, 'exists': shortcutExists};
        case 'createDesktopShortcut':
        case 'createDesktopShortcutWithIcon':
          return true;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_windowsChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, null);
    tempDir.deleteSync(recursive: true);
  });

  /// 交替放行真实时间（IO）与 fake 微任务/定时器（channel 回包、setState），
  /// 直到 _loadSettings 的多跳异步链完成
  Future<void> settle(WidgetTester tester) async {
    for (int i = 0; i < 15; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 16)));
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> openSettings(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showDialog(
              context: context,
              builder: (_) => SystemSettingsDialog(config: TaskConfig()),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pump();
    await settle(tester);
    expect(tester.takeException(), isNull);
  }

  testWidgets('已存在快捷方式：显示覆盖提示，确认后创建并反馈', (tester) async {
    shortcutExists = true;
    await openSettings(tester);

    expect(find.text('创建桌面快捷方式'), findsOneWidget);
    expect(find.text('桌面已存在，创建将覆盖'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, '创建'));
    await settle(tester);

    expect(find.text('桌面快捷方式已存在'), findsOneWidget);
    expect(find.textContaining('猫猫睡觉.lnk'), findsWidgets);
    expect(find.text('覆盖创建'), findsOneWidget);

    invokedMethods.clear();
    await tester.tap(find.text('覆盖创建'));
    await settle(tester);

    expect(invokedMethods, contains('getDesktopShortcutInfo'));
    expect(
      invokedMethods.any((m) =>
          m == 'createDesktopShortcut' || m == 'createDesktopShortcutWithIcon'),
      isTrue,
      reason: '确认后必须调用创建通道',
    );
    expect(find.text('桌面快捷方式已创建'), findsOneWidget);
  });

  testWidgets('不存在快捷方式：确认弹窗可取消，不触发创建', (tester) async {
    shortcutExists = false;
    await openSettings(tester);

    expect(find.text('桌面上还没有快捷方式'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, '创建'));
    await settle(tester);

    expect(find.text('确定创建'), findsOneWidget);
    expect(find.text('覆盖创建'), findsNothing);

    invokedMethods.clear();
    await tester.tap(find.text('取消'));
    await settle(tester);

    expect(invokedMethods, isEmpty);
  });

  testWidgets('确认前重新查询状态：弹窗展示的路径来自 getDesktopShortcutInfo', (tester) async {
    shortcutExists = true;
    shortcutPath = r'D:\OneDrive\Desktop\猫猫睡觉.lnk';
    await openSettings(tester);

    await tester.tap(find.widgetWithText(OutlinedButton, '创建'));
    await settle(tester);

    expect(find.textContaining(r'D:\OneDrive\Desktop\猫猫睡觉.lnk'), findsWidgets);
  });
}
