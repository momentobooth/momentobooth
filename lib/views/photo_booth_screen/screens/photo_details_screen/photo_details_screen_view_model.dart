import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:mobx/mobx.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/printing_manager.dart';
import 'package:momento_booth/managers/project_manager.dart';
import 'package:momento_booth/models/gallery_image.dart';
import 'package:momento_booth/models/maker_note_data.dart';
import 'package:momento_booth/src/rust/api/images.dart';
import 'package:momento_booth/src/rust/models/images.dart';
import 'package:momento_booth/views/base/screen_view_model_base.dart';
import 'package:path/path.dart' as path;

part 'photo_details_screen_view_model.g.dart';

class PhotoDetailsScreenViewModel = PhotoDetailsScreenViewModelBase with _$PhotoDetailsScreenViewModel;

abstract class PhotoDetailsScreenViewModelBase extends ScreenViewModelBase with Store {

  final String photoId;

  PhotoDetailsScreenViewModelBase({
    required super.contextAccessor,
    required this.photoId,
  }) {
    unawaited(_loadIsThreePhotoCollage());
  }

  Directory get outputDir => getIt<ProjectManager>().getOutputDir();
  bool get showGetQrButton => getIt<ProjectManager>().settings.showGetQrButton;
  /// Whether the photo is a collage of three photos, which decides the print sizes to choose from. Null while it is
  /// read from the photo.
  @readonly
  bool? _isThreePhotoCollage;

  @computed
  bool get showPrintButton {
    final isThreePhotoCollage = _isThreePhotoCollage;
    return isThreePhotoCollage != null && getIt<PrintingManager>().canPrint(isThreePhotoCollage: isThreePhotoCollage);
  }

  Future<void> _loadIsThreePhotoCollage() async {
    bool isThreePhotoCollage = false;
    try {
      isThreePhotoCollage = (await makerNoteData)?.sourcePhotos.length == 3;
    } catch (error, stackTrace) {
      logWarning("Could not read the source photos of $photoId", error, stackTrace);
    }
    runInAction(() => _isThreePhotoCollage = isThreePhotoCollage);
  }
  File? get file => File(path.join(outputDir.path, photoId));
  Future<List<MomentoBoothExifTag>> get metadata async => await getMomentoBoothExifTagsFromFile(imageFilePath: file!.path);
  Future<GalleryImage> get galleryImage async => GalleryImage(file: file!, exifTags: await metadata);
  Future<MakerNoteData?> get makerNoteData async => (await galleryImage).makerNoteData;

  @observable
  late String printText = localizations.genericPrintButton;

  @observable
  bool printEnabled = true;

  @readonly
  Size? _imageSize;

  void onImageDecoded(Size size) => _imageSize = size;

}
