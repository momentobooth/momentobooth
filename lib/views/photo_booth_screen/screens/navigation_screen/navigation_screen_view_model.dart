import 'package:mobx/mobx.dart';
import 'package:momento_booth/extensions/build_context_extension.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/project_manager.dart';
import 'package:momento_booth/managers/settings_manager.dart';
import 'package:momento_booth/views/base/screen_view_model_base.dart';

part 'navigation_screen_view_model.g.dart';

class NavigationScreenViewModel = NavigationScreenViewModelBase with _$NavigationScreenViewModel;

abstract class NavigationScreenViewModelBase extends ScreenViewModelBase with Store {

  NavigationScreenViewModelBase({
    required super.contextAccessor,
  });

  
  bool get enableSingleCapture => getIt<ProjectManager>().settings.enableSingleCapture;
  bool get enableCollageCapture => getIt<ProjectManager>().settings.enableCollageCapture;
  bool get enableRecording => getIt<SettingsManager>().settings.debug.enableVideoMode;
  bool get showGallery => getIt<ProjectManager>().settings.showGallery;
  /// There is nothing to choose with a single language. An empty list stands for all languages.
  bool get showLanguageButton => getIt<ProjectManager>().settings.availableLanguages.length != 1;

  @computed
  List<String> get changeLanguageTexts {
    if (getIt<ProjectManager>().availableLocalizations.isNotEmpty) {
      return getIt<ProjectManager>().availableLocalizations.map((loc) => loc.changeLanguage).toList();
    } else {
      // This should cover both the system default language and when a language override is set in the project.
      return [contextAccessor.buildContext.localizations.changeLanguage];
    }
  }

}
