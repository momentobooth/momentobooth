import 'dart:async';
import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momento_booth/app_localizations.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/action_manager.dart';
import 'package:momento_booth/managers/printing_manager.dart';
import 'package:momento_booth/managers/project_manager.dart';
import 'package:momento_booth/managers/stats_manager.dart';
import 'package:momento_booth/models/settings.dart';
import 'package:momento_booth/src/rust/frb_generated.dart';
import 'package:momento_booth/src/rust/utils/ffsend_client.dart';
import 'package:momento_booth/views/components/dialogs/language_choice_dialog.dart';
import 'package:momento_booth/views/components/dialogs/print_dialog.dart';
import 'package:momento_booth/views/components/dialogs/qr_share_dialog.dart';
import 'package:momento_booth/views/photo_booth_screen/theme/photo_booth_theme.dart';

import '../../helpers/fakes.dart';

class _FakeRustApi implements RustLibApi {

  late Stream<FfSendTransferProgress> upload;

  @override
  Stream<FfSendTransferProgress> crateApiFfsendFfsendUploadFile({
    required String hostUrl,
    required String filePath,
    String? downloadFilename,
    int? maxDownloads,
    int? expiresAfterSeconds,
    required Duration controlCommandTimeout,
    required Duration transferTimeout,
  }) => upload;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

}

class _FakeStatsManager implements StatsManager {

  int uploads = 0;

  @override
  void addUploadedPhoto() => uploads++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

}

Widget _app(Widget child) {
  return FluentApp(
    theme: FluentThemeData(extensions: [PhotoBoothTheme.defaultBasic(primaryColor: Colors.blue)]),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Center(child: child),
  );
}

/// The dialogs do not fit on the default screen of the tests, with its wide test font.
void useBoothScreen(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {

  final rustApi = _FakeRustApi();
  late ActionManager actions;

  setUpAll(() => RustLib.initMock(api: rustApi));

  setUp(() => actions = registerActionDependencies().actions);

  tearDown(() async => await getIt.reset());

  group('print dialog', () {
    late List<(PrintSize, int)> prints;

    Future<void> pumpDialog(WidgetTester tester, Map<PrintSize, int?> copiesPerPrint) async {
      useBoothScreen(tester);
      prints = [];
      getIt
        ..registerSingleton<ProjectManager>(FakeProjectManager())
        ..registerSingleton<PrintingManager>(FakePrintingManager(copiesPerPrint));
      await tester.pumpWidget(_app(PrintDialog(onCancel: () {}, onPrintPressed: (size, copies) => prints.add((size, copies)))));
      await tester.pumpAndSettle();
    }

    Map<String, dynamic> copiesSchema() {
      final schema = actions.current.firstWhere((action) => action.name == "set_copies").inputSchema;
      return (schema["properties"] as Map<String, dynamic>)["copies"] as Map<String, dynamic>;
    }

    testWidgets('set_copies rounds physical copies up to whole prints', (tester) async {
      await pumpDialog(tester, {PrintSize.normal: 2});
      expect(copiesSchema()["maximum"], 10);

      await actions.callAction("set_copies", parameters: {"copies": 4});
      expect(actions.lastResponse!.message, "Number of copies set to 4");

      await actions.callAction("set_copies", parameters: {"copies": 3});
      expect(actions.lastResponse!.success, isTrue);
      expect(actions.lastResponse!.message, startsWith("Number of copies set to 4, rounded up"));

      await actions.callAction("print");
      expect(prints, [(PrintSize.normal, 2)]);
      expect(actions.lastResponse!.message, contains("4 copies at normal size"));
    });

    testWidgets('set_copies stops at the maximum and says so', (tester) async {
      await pumpDialog(tester, {PrintSize.normal: 2});

      await actions.callAction("set_copies", parameters: {"copies": 50});
      expect(actions.lastResponse!.message, "Number of copies set to 10, which is the maximum");

      await actions.callAction("print");
      expect(prints, [(PrintSize.normal, 5)]);
    });

    testWidgets('set_copies counts prints when the copies per print are unknown', (tester) async {
      await pumpDialog(tester, {PrintSize.normal: null});
      expect(copiesSchema()["maximum"], 5);

      await actions.callAction("set_copies", parameters: {"copies": 3});
      await actions.callAction("print");
      expect(prints, [(PrintSize.normal, 3)]);
    });

    testWidgets('the accepted copies follow the print size', (tester) async {
      await pumpDialog(tester, {PrintSize.normal: 1, PrintSize.small: 4});
      expect(copiesSchema()["maximum"], 5);

      await actions.callAction("set_size", parameters: {"size": "small"});
      expect(copiesSchema()["maximum"], 20);

      await tester.pump();
      await tester.tap(find.text("Normal"));
      await tester.pumpAndSettle();
      expect(copiesSchema()["maximum"], 5);
    });
  });

  group('QR dialog', () {
    testWidgets('shows the upload progress, and leaves no actions behind when closed during the upload', (tester) async {
      final stats = _FakeStatsManager();
      getIt.registerSingleton<StatsManager>(stats);
      useBoothScreen(tester);
      final upload = StreamController<FfSendTransferProgress>();
      addTearDown(upload.close);
      rustApi.upload = upload.stream;
      await tester.pumpWidget(_app(QrShareDialog(file: File("photo.jpg"), onDismiss: () {})));
      expect(actions.currentScopes, ["QR Share Dialog"]);

      upload.add(const FfSendTransferProgress(isFinished: false, transferredBytes: 50, totalBytes: 200));
      await tester.pump();
      await tester.pump();
      expect(tester.widget<ProgressRing>(find.byType(ProgressRing)).value, 25);

      await tester.pumpWidget(_app(const SizedBox()));
      expect(actions.currentScopes, isEmpty);

      upload.add(const FfSendTransferProgress(isFinished: true, transferredBytes: 200, totalBytes: 200, downloadUrl: "https://example.com"));
      await tester.pump(const Duration(seconds: 1));
      expect(actions.currentScopes, isEmpty);
      expect(stats.uploads, 1);
    });
  });

  group('language dialog', () {
    test('set_language only accepts the languages of the project', () async {
      final project = FakeProjectManager();
      project.settings = project.settings.copyWith(availableLanguages: [Language.dutch, Language.english]);
      getIt.registerSingleton<ProjectManager>(project);
      final chosen = <Language>[];
      final dialog = LanguageChoiceDialog(onChosen: chosen.add, onCancel: () {});
      actions.pushActions(() => dialog.actions, dialog.scopeName, Object());

      for (final code in ["de", 5, null]) {
        await actions.callAction("set_language", parameters: {"language_code": code});
        expect(actions.lastResponse!.success, isFalse);
      }
      await actions.callAction("set_language", parameters: {"language_code": "nl"});

      expect(actions.lastResponse!.success, isTrue);
      expect(chosen, [Language.dutch]);
    });
  });

}
