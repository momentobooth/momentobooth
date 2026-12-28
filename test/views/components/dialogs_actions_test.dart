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
import 'package:momento_booth/models/app_action.dart';
import 'package:momento_booth/models/settings.dart';
import 'package:momento_booth/src/rust/frb_generated.dart';
import 'package:momento_booth/src/rust/utils/ffsend_client.dart';
import 'package:momento_booth/views/base/build_context_abstractor.dart';
import 'package:momento_booth/views/base/build_context_accessor.dart';
import 'package:momento_booth/views/components/dialogs/language_choice_dialog.dart';
import 'package:momento_booth/views/components/dialogs/print_collected_dialog.dart';
import 'package:momento_booth/views/components/dialogs/print_dialog.dart';
import 'package:momento_booth/views/components/dialogs/printing_error_dialog.dart';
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

/// Opens dialogs in the same way as the screens.
class _DialogHost with BuildContextAbstractor {

  @override
  final BuildContextAccessor contextAccessor = BuildContextAccessor();

}

/// Pumps an app with a home and a share screen on top of it, to open dialogs from.
Future<_DialogHost> _pumpHost(WidgetTester tester) async {
  useBoothScreen(tester);
  final host = _DialogHost();
  await tester.pumpWidget(_app(const Text("home")));
  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  unawaited(navigator.push(PageRouteBuilder<void>(pageBuilder: (context, _, _) {
    host.contextAccessor.buildContext = context;
    return const Text("share screen");
  })));
  await tester.pumpAndSettle();
  return host;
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

  /// Also pumps a frame, as the next call waits for it.
  Future<void> callAction(WidgetTester tester, String name, {Map<String, dynamic> parameters = const {}}) async {
    await actions.callAction(name, parameters: parameters);
    await tester.pump();
  }

  group('print dialog', () {
    late List<(PrintSize, int)> prints;

    Future<_DialogHost> pumpDialog(WidgetTester tester, Map<PrintSize, int?> copiesPerPrint) async {
      prints = [];
      getIt
        ..registerSingleton<ProjectManager>(FakeProjectManager())
        ..registerSingleton<PrintingManager>(FakePrintingManager(copiesPerPrint));
      final host = await _pumpHost(tester);
      unawaited(host.showUserDialog<void>(
        barrierDismissible: false,
        dialog: PrintDialog(
          onCancel: () => host.navigator.pop(),
          onPrintPressed: (size, copies) {
            host.navigator.pop();
            prints.add((size, copies));
          },
        ),
      ));
      await tester.pumpAndSettle();
      return host;
    }

    testWidgets('a second print or cancel does nothing while the dialog closes', (tester) async {
      await pumpDialog(tester, {PrintSize.normal: 1});
      // Without awaiting, as both can arrive in the same burst.
      unawaited(actions.callAction("print"));
      unawaited(actions.callAction("print"));
      await tester.pump();
      expect(actions.lastResponse!.success, isFalse);

      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(PrintDialog), findsOneWidget);
      await callAction(tester, "cancel");
      expect(actions.lastResponse!.success, isFalse);

      await tester.pumpAndSettle();
      expect(prints, hasLength(1));
      expect(find.text("share screen"), findsOneWidget);
      expect(actions.currentScopes, isEmpty);
    });

    testWidgets('the actions of the screen end as soon as the dialog opens', (tester) async {
      final host = await pumpDialog(tester, {PrintSize.normal: 1});
      host.navigator.pop();
      await tester.pumpAndSettle();
      int opened = 0;
      actions.pushActions(() => [
        AppAction(name: "open", title: "", description: "", callback: (_, response) {
          opened++;
          unawaited(host.showUserDialog<void>(barrierDismissible: false, dialog: PrintDialog(onCancel: () {}, onPrintPressed: (_, _) {})));
          response(true, "opened");
        }),
      ], "Screen", Object());

      unawaited(actions.callAction("open"));
      unawaited(actions.callAction("open"));
      await tester.pumpAndSettle();

      expect(opened, 1);
      expect(actions.currentScopes, ["Screen", "Print Dialog"]);
    });

    Map<String, dynamic> copiesSchema() {
      final schema = actions.current.firstWhere((action) => action.name == "set_copies").inputSchema;
      return (schema["properties"] as Map<String, dynamic>)["copies"] as Map<String, dynamic>;
    }

    testWidgets('set_copies rounds physical copies up to whole prints', (tester) async {
      await pumpDialog(tester, {PrintSize.normal: 2});
      expect(copiesSchema()["maximum"], 10);

      await callAction(tester, "set_copies", parameters: {"copies": 4});
      expect(actions.lastResponse!.message, "Number of copies set to 4");

      await callAction(tester, "set_copies", parameters: {"copies": 3});
      expect(actions.lastResponse!.success, isTrue);
      expect(actions.lastResponse!.message, startsWith("Number of copies set to 4, rounded up"));

      await callAction(tester, "print");
      expect(prints, [(PrintSize.normal, 2)]);
      expect(actions.lastResponse!.message, contains("4 copies at normal size"));
    });

    testWidgets('set_copies stops at the maximum and says so', (tester) async {
      await pumpDialog(tester, {PrintSize.normal: 2});

      await callAction(tester, "set_copies", parameters: {"copies": 50});
      expect(actions.lastResponse!.message, "Number of copies set to 10, which is the maximum");

      await callAction(tester, "print");
      expect(prints, [(PrintSize.normal, 5)]);
    });

    testWidgets('set_copies counts prints when the copies per print are unknown', (tester) async {
      await pumpDialog(tester, {PrintSize.normal: null});
      expect(copiesSchema()["maximum"], 5);

      await callAction(tester, "set_copies", parameters: {"copies": 3});
      await callAction(tester, "print");
      expect(prints, [(PrintSize.normal, 3)]);
    });

    testWidgets('the accepted copies follow the print size', (tester) async {
      await pumpDialog(tester, {PrintSize.normal: 1, PrintSize.small: 4});
      expect(copiesSchema()["maximum"], 5);

      await callAction(tester, "set_size", parameters: {"size": "small"});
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
      final upload = StreamController<FfSendTransferProgress>();
      addTearDown(upload.close);
      rustApi.upload = upload.stream;
      final host = await _pumpHost(tester);
      unawaited(host.showUserDialog<void>(barrierDismissible: false, dialog: QrShareDialog(file: File("photo.jpg"), onDismiss: () => host.navigator.pop())));
      expect(actions.currentScopes, ["QR Share Dialog"]);
      // The progress ring keeps animating, so there is no moment that everything has settled.
      await tester.pump();

      upload.add(const FfSendTransferProgress(isFinished: false, transferredBytes: 50, totalBytes: 200));
      await tester.pump();
      await tester.pump();
      expect(tester.widget<ProgressRing>(find.byType(ProgressRing)).value, 25);

      host.navigator.pop();
      expect(actions.currentScopes, isEmpty);

      upload.add(const FfSendTransferProgress(isFinished: true, transferredBytes: 200, totalBytes: 200, downloadUrl: "https://example.com"));
      await tester.pump(const Duration(seconds: 1));
      expect(actions.currentScopes, isEmpty);
      expect(stats.uploads, 1);
    });
  });

  testWidgets('dialogs that only inform guests can be closed', (tester) async {
    getIt.registerSingleton<ProjectManager>(FakeProjectManager());
    final host = await _pumpHost(tester);
    for (final dialog in [
      PrintingErrorDialog(onDismiss: () => host.navigator.pop()),
      PrintCollectedDialog(onDismiss: () => host.navigator.pop()),
    ]) {
      unawaited(host.showUserDialog<void>(barrierDismissible: true, dialog: dialog));
      await tester.pump(const Duration(seconds: 1));

      await callAction(tester, "continue");
      expect(actions.lastResponse!.success, isTrue);
      expect(actions.currentScopes, isEmpty);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byWidget(dialog), findsNothing);
      expect(find.text("share screen"), findsOneWidget);
    }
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
