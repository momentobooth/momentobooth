import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/action_manager.dart';
import 'package:momento_booth/managers/photos_manager.dart';
import 'package:momento_booth/managers/sfx_manager.dart';
import 'package:momento_booth/models/gallery_group.dart';
import 'package:momento_booth/models/gallery_image.dart';
import 'package:momento_booth/models/photo_capture.dart';
import 'package:momento_booth/src/rust/models/images.dart';
import 'package:momento_booth/views/base/build_context_accessor.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/collage_maker_screen/collage_maker_screen_controller.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/collage_maker_screen/collage_maker_screen_view_model.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/gallery_screen/gallery_screen_controller.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/gallery_screen/gallery_screen_view_model.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/photo_details_screen/photo_details_screen_controller.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/photo_details_screen/photo_details_screen_view_model.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/share_screen/share_screen_controller.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/share_screen/share_screen_view_model.dart';

import '../../helpers/fakes.dart';

class _FakeCollageMakerViewModel implements CollageMakerScreenViewModel {

  @override
  bool isGeneratingImage = false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

}

class _FakeGalleryViewModel implements GalleryScreenViewModel {

  @override
  List<GalleryGroup>? imageGroups;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

}

/// Remembers which photo is opened instead of opening it.
class _GalleryController extends GalleryScreenController {

  File? opened;

  _GalleryController({required super.viewModel}) : super(contextAccessor: BuildContextAccessor());

  @override
  void openPhoto(File file) => opened = file;

}

class _FakeShareViewModel implements ShareScreenViewModel {

  @override
  bool canRetake = true;

  @override
  bool get showGetQrButton => false;

  @override
  bool get showPrintButton => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

}

class _FakeSfxManager implements SfxManager {

  @override
  Future<void> playShareScreenSound() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

}

class _FakePhotoDetailsViewModel implements PhotoDetailsScreenViewModel {

  @override
  bool showGetQrButton = true;

  @override
  bool showPrintButton = true;

  @override
  bool printEnabled = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

}

void main() {

  TestWidgetsFlutterBinding.ensureInitialized();
  late ActionManager actions;

  setUp(() => actions = registerActionDependencies().actions);

  tearDown(() async => await getIt.reset());

  group('collage maker', () {
    late PhotosManager photos;
    late _FakeCollageMakerViewModel viewModel;

    setUp(() {
      photos = PhotosManager();
      photos.photos.addAll([for (int i = 0; i < 3; i++) PhotoCapture(filename: "$i.jpg", data: Uint8List(0))]);
      getIt.registerSingleton<PhotosManager>(photos);
      CollageMakerScreenController(viewModel: viewModel = _FakeCollageMakerViewModel(), contextAccessor: BuildContextAccessor());
    });

    test('select_pictures selects the numbered pictures', () async {
      await actions.callAction("select_pictures", parameters: {"selected": [3, 1, 3]});

      expect(actions.lastResponse!.success, isTrue);
      expect(photos.chosen, [2, 0]);
    });

    test('select_pictures refuses invalid input and keeps the selection', () async {
      photos.chosen.add(1);
      for (final selected in [null, "1", ["one"], [0], [1, 4]]) {
        await actions.callAction("select_pictures", parameters: {"selected": selected});
        expect(actions.lastResponse!.success, isFalse, reason: "$selected");
      }
      expect(photos.chosen, [1]);
    });

    test('select_all_pictures selects the pictures that were taken', () async {
      await actions.callAction("select_all_pictures");

      expect(photos.chosen, [0, 1, 2]);
      expect(actions.actionHistory.values.single.tool, "select_all_pictures");
    });

    test('nothing can be done while the collage is generated', () async {
      photos.chosen.add(1);
      viewModel.isGeneratingImage = true;

      await actions.callAction("continue");

      expect(actions.lastResponse!.success, isFalse);
      expect(actions.current, isEmpty);
    });

    test('continue fails without a selection', () async {
      await actions.callAction("continue");

      expect(actions.lastResponse!.success, isFalse);
    });
  });

  test('open_latest_picture fails without pictures', () async {
    GalleryScreenController(viewModel: _FakeGalleryViewModel(), contextAccessor: BuildContextAccessor());

    await actions.callAction("open_latest_picture");

    expect(actions.lastResponse!.success, isFalse);
  });

  test('open_latest_picture opens the latest picture in any sort order', () async {
    GalleryImage image(String name, DateTime created) => GalleryImage(file: File(name), exifTags: [MomentoBoothExifTag.createDate(created)]);
    final controller = _GalleryController(viewModel: _FakeGalleryViewModel()..imageGroups = [
      GalleryGroup(title: "1 person", images: [image("old.jpg", DateTime(2026, 1, 1))]),
      GalleryGroup(title: "2 people", images: [image("older.jpg", DateTime(2025, 1, 1)), image("latest.jpg", DateTime(2026, 2, 1))]),
    ]);

    await actions.callAction("open_latest_picture");

    expect(controller.opened?.path, "latest.jpg");
  });

  test('the share screen offers what its button does', () {
    getIt.registerSingleton<SfxManager>(_FakeSfxManager());
    final viewModel = _FakeShareViewModel();
    ShareScreenController(viewModel: viewModel, contextAccessor: BuildContextAccessor());
    List<String> names() => actions.current.map((action) => action.name).toList();
    expect(names(), ["retake", "continue"]);

    viewModel.canRetake = false;
    expect(names(), ["change_collage", "continue"]);
  });

  test('hidden and disabled buttons have no action', () {
    final viewModel = _FakePhotoDetailsViewModel();
    PhotoDetailsScreenController(viewModel: viewModel, contextAccessor: BuildContextAccessor());
    List<String> names() => actions.current.map((action) => action.name).toList();
    expect(names(), ["back", "share_with_qr_code_dialog", "open_print_dialog"]);

    viewModel.printEnabled = false;
    expect(names(), ["back", "share_with_qr_code_dialog"]);

    viewModel
      ..printEnabled = true
      ..showPrintButton = false
      ..showGetQrButton = false;
    expect(names(), ["back"]);
  });

}
