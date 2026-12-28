import 'package:mobx/mobx.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/action_manager.dart';
import 'package:momento_booth/managers/printing_manager.dart';
import 'package:momento_booth/managers/project_manager.dart';
import 'package:momento_booth/managers/settings_manager.dart';
import 'package:momento_booth/models/project_settings.dart';
import 'package:momento_booth/models/settings.dart';
import 'package:talker/talker.dart';

class FakeSettingsManager implements SettingsManager {

  final Observable<Settings> _settings = Observable(Settings.withDefaults());

  @override
  Settings get settings => _settings.value;

  set settings(Settings settings) => runInAction(() => _settings.value = settings);

  @override
  Future<void> updateAndSave(Settings settings) async => this.settings = settings;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

}

class FakeProjectManager implements ProjectManager {

  @override
  ProjectSettings settings = ProjectSettings.withDefaults();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

}

class FakePrintingManager implements PrintingManager {

  /// The physical copies per print for every size, null when it depends on the printer.
  final Map<PrintSize, int?> copies;

  FakePrintingManager(this.copies);

  @override
  List<PrintSize> choosableSizes({required bool isThreePhotoCollage}) => copies.keys.toList();

  @override
  int? copiesPerPrint(PrintSize chosen, {required bool isThreePhotoCollage}) => copies[chosen];

  @override
  PrintSize printSizeFor(PrintSize chosen, {required bool isThreePhotoCollage}) => chosen;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

}

/// Registers a quiet logger, settings with control enabled, and an [ActionManager]. Call `getIt.reset` afterwards.
({FakeSettingsManager settings, ActionManager actions}) registerActionDependencies() {
  final settings = FakeSettingsManager();
  settings.settings = settings.settings.copyWith.control(enable: true);
  getIt
    ..registerSingleton<Talker>(Talker(settings: TalkerSettings(useConsoleLogs: false)))
    ..registerSingleton<SettingsManager>(settings);
  final actions = ActionManager();
  getIt.registerSingleton<ActionManager>(actions);
  return (settings: settings, actions: actions);
}
