import 'dart:io';
import 'dart:math';

import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:mobx/mobx.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/photos_manager.dart';
import 'package:momento_booth/managers/project_manager.dart';
import 'package:momento_booth/managers/settings_manager.dart';
import 'package:momento_booth/models/gallery_group.dart';
import 'package:momento_booth/models/gallery_image.dart';
import 'package:momento_booth/src/rust/api/images.dart';
import 'package:momento_booth/src/rust/models/images.dart';
import 'package:momento_booth/views/base/screen_view_model_base.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/gallery_screen/gallery_screen_view.dart';
import 'package:path/path.dart' hide context;

part 'gallery_screen_view_model.g.dart';

class GalleryScreenViewModel = GalleryScreenViewModelBase with _$GalleryScreenViewModel;

abstract class GalleryScreenViewModelBase extends ScreenViewModelBase with Store {

  GalleryScreenViewModelBase({
    required super.contextAccessor,
  }) {
    findImages();
  }

  ScrollController myScrollController = ScrollController();

  final DateFormat formatter = DateFormat("MMM dd – HH:mm");

  Directory get outputDir => getIt<ProjectManager>().getOutputDir();
  String get baseName => getIt<PhotosManager>().baseName;

  bool get isFaceRecognitionEnabled => getIt<SettingsManager>().settings.faceRecognition.enable;

  @readonly
  List<GalleryGroup>? _imageGroups;

  @observable
  List<String>? imageNames;
  List<int> ranges = [1, 2, 3, 4, 6, 10, 15];

  @observable
  SortBy sortBy = SortBy.time;

  void onSortByChanged(SortBy newSortBy) {
    sortBy = newSortBy;
    findImages();
  }

  void filterImages(List<String> matchingImagesStrings) {
    imageNames = matchingImagesStrings;
    findImages();
  }

  String getBucket(int? num) {
    if (num == null || num == 0) return "Unknown";
    if (num == 1) return "1 person";

    for (int i = 0; i < ranges.length-1; i++) {
      bool isRange = ranges[i+1] - ranges[i] > 1;
      if (num >= ranges[i] && num < ranges[i+1]) return isRange ? "${ranges[i]}-${ranges[i+1]-1} people" : "${ranges[i]} people";
    }

    return "> ${ranges.last} people";
  }

  /// How many images [findImages] reads EXIF data from at the same time. Opening a file on a network share takes around
  /// 100 ms regardless of how much is read, so reading the images one by one keeps the gallery empty for minutes on a
  /// large project on a NAS.
  static const int _maxParallelExifReads = 8;

  /// Incremented by every [findImages] call, so that an earlier call that finishes later does not overwrite the result.
  int _findImagesGeneration = 0;

  @readonly
  bool _isLoading = false;

  @action
  Future<void> findImages() async {
    final int generation = ++_findImagesGeneration;
    _isLoading = true;
    try {
      final outputDirFiles = await outputDir.list().toList();
      final List<File> eligibleFiles = outputDirFiles.whereType<File>()
        .where((file) => basename(file.path).startsWith(baseName))
        .where((file) => imageNames == null || imageNames!.contains(basename(file.path)))
        .toList();

      final List<GalleryImage> imagesWithExif = await _readExifTags(eligibleFiles);
      if (generation != _findImagesGeneration) return;

      _imageGroups = _groupImages(imagesWithExif);
    } finally {
      if (generation == _findImagesGeneration) _isLoading = false;
    }
  }

  /// Reads the EXIF data of [files], at most [_maxParallelExifReads] at a time, and returns the images in the order of
  /// [files].
  Future<List<GalleryImage>> _readExifTags(List<File> files) async {
    final List<List<MomentoBoothExifTag>> exifTags = List.filled(files.length, const []);
    int nextIndex = 0;

    Future<void> readRemaining() async {
      while (nextIndex < files.length) {
        final int index = nextIndex++;
        exifTags[index] = await getMomentoBoothExifTagsFromFile(imageFilePath: files[index].path);
      }
    }

    await Future.wait(List.generate(min(_maxParallelExifReads, files.length), (_) => readRemaining()));
    return [
      for (final (index, file) in files.indexed) GalleryImage(file: file, exifTags: exifTags[index]),
    ];
  }

  List<GalleryGroup> _groupImages(List<GalleryImage> imagesWithExif) {
    if (sortBy == SortBy.time) {
      // Group images and sort within groups
      return imagesWithExif
          .groupListsBy((image) {
              var date = image.createdDate;
              return DateTime(
                date.year,
                date.month,
                date.day,
                date.hour,
              );
          })
          .entries
          .map((entry) => GalleryGroup(
              title: formatter.format(entry.key),
              createdDayAndHour: entry.key,
              images: entry.value
                ..sort((a, b) => b.createdDate.compareTo(a.createdDate))))
          .toList()
        ..sort((a, b) => (b.createdDayAndHour!).compareTo(a.createdDayAndHour!));
    } else {
      // Group images and sort within groups
      return imagesWithExif
          .groupListsBy((image) => getBucket(image.makerNoteData?.peopleCount))
          .entries
          .map((entry) => GalleryGroup(
              title: entry.key,
              images: entry.value
                ..sort((a, b) => (a.makerNoteData?.peopleCount ?? 0).compareTo(b.makerNoteData?.peopleCount ?? 0))))
          .toList()
        ..sort((a, b) => (a.images.first.makerNoteData?.peopleCount ?? 0).compareTo(b.images.first.makerNoteData?.peopleCount ?? 0));
    }
  }

}
