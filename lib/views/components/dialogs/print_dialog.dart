import 'package:fluent_ui/fluent_ui.dart' show Colors, FluentTheme;
import 'package:flutter/material.dart' hide Colors;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:momento_booth/app_localizations.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/printing_manager.dart';
import 'package:momento_booth/models/app_action.dart';
import 'package:momento_booth/models/app_action_example.dart';
import 'package:momento_booth/models/settings.dart';
import 'package:momento_booth/utils/speech_phrases.dart';
import 'package:momento_booth/views/base/has_actions_mixin.dart';
import 'package:momento_booth/views/components/buttons/photo_booth_filled_button.dart';
import 'package:momento_booth/views/components/buttons/photo_booth_outlined_button.dart';
import 'package:momento_booth/views/components/dialogs/modal_dialog.dart';

class PrintDialog extends StatefulWidget {

  final VoidCallback onCancel;

  /// Called with the print size to print at, which is split instead of the chosen normal size for a collage of three
  /// photos (see [PrintingManagerBase.printSizeFor]).
  final void Function(PrintSize size, int copies) onPrintPressed;
  final int maxPrints;
  final bool isThreePhotoCollage;

  const PrintDialog({
    super.key,
    required this.onCancel,
    required this.onPrintPressed,
    this.maxPrints = 5,
    this.isThreePhotoCollage = false,
  });

  @override
  State<PrintDialog> createState() => _PrintDialogState();

}

class _PrintDialogState extends State<PrintDialog> with HasActionsMixin {

  /// The print sizes users choose from. Split prints follow from the photo, so they are not a choice.
  List<PrintSize> get _choices => getIt<PrintingManager>().choosableSizes(isThreePhotoCollage: widget.isThreePhotoCollage);

  int numPrints = 1;
  late PrintSize printSize = _choices.firstOrNull ?? PrintSize.normal;

  /// How many physical copies come out of one print. Null when the routes of this print size produce a different number
  /// of physical copies.
  int? get _copiesPerPrint => getIt<PrintingManager>().copiesPerPrint(printSize, isThreePhotoCollage: widget.isThreePhotoCollage);

  /// What guests get, the physical copies, while [numPrints] counts prints.
  int get _shownCopies => numPrints * (_copiesPerPrint ?? 1);

  int get _maxCopies => widget.maxPrints * (_copiesPerPrint ?? 1);

  List<String> get sizeEnumOptions => _choices.map((e) => e.name).toList();

  @override
  List<AppAction> get actions => [
    AppAction(
      name: "cancel",
      callback: (_, response) { widget.onCancel(); response(true, "Cancel button pressed"); },
      title: 'Cancel',
      description: 'Presses the cancel button in the print dialog.',
      examples: cancelPhrasesExamples
    ),
    AppAction(
      name: "set_copies",
      callback: setCopiesAPI,
      title: 'Set Copies',
      description: (_copiesPerPrint ?? 1) > 1
          ? 'Sets the number of copies to print. They are printed $_copiesPerPrint at a time, so other numbers are rounded up.'
          : 'Sets the number of copies to print.',
      inputSchema: { "type": "object", "properties": { "copies": { "type": "integer", "description": "The number of copies to print", "minimum": 1, "maximum": _maxCopies } }, "required": ["copies"], "additionalProperties": false },
      inputSchemaExample: '{ "copies": integer between 1 and $_maxCopies }',
      examples: [
        AppActionExample(phrase: "set copies to {copies:1}", arguments: { "copies": 1 }),
        AppActionExample(phrase: "make {copies:three} copies", arguments: { "copies": 3 }),
        AppActionExample(phrase: "change copies to {copies:four}", arguments: { "copies": 4 }),
        AppActionExample(phrase: "set number of copies to {copies:2}", arguments: { "copies": 2 }),
      ],
    ),
    AppAction(
      name: "set_size",
      callback: setSizeAPI,
      title: 'Set Size',
      description: 'Sets the print size.',
      inputSchema: { "type": "object", "properties": { "size": { "enum": sizeEnumOptions, "description": "The print size to set" } }, "required": ["size"], "additionalProperties": false },
      inputSchemaExample: '{ "size": one of ${sizeEnumOptions.map((e) => '"$e"').join(", ")} }',
      examples: [
        for (final size in sizeEnumOptions)
          for (final phrase in const ["set print size to", "change size to"])
            AppActionExample(phrase: "$phrase {size:$size}", arguments: { "size": size }),
      ],
    ),
    AppAction(
      name: "print",
      callback: (_, response) { widget.onPrintPressed(getIt<PrintingManager>().printSizeFor(printSize, isThreePhotoCollage: widget.isThreePhotoCollage), numPrints); response(true, "Print button pressed, printing $_shownCopies copies at ${printSize.name} size"); },
      title: 'Print',
      description: 'Presses the print button in the print dialog.',
      examples: printPhrasesExamples
    ),
  ];

  void _setPrintSize(PrintSize size) {
    setState(() => printSize = size);
    // The number of copies per print depends on the size, and with it the numbers that set_copies accepts.
    pushActions();
  }

  void setSizeAPI(Map<String, dynamic> params, Function(bool, String) response) {
    final sizeStr = params["size"];
    if (sizeStr == null) {
      response(false, "Missing 'size' parameter");
      return;
    }
    if (sizeStr is! String) {
      response(false, "Invalid 'size' parameter: must be a string");
      return;
    }
    final size = _choices.where((e) => e.name == sizeStr).firstOrNull;
    if (size == null) {
      response(false, "Invalid 'size' parameter: must be one of ${sizeEnumOptions.join(", ")}");
      return;
    }
    _setPrintSize(size);
    response(true, "Print size set to $sizeStr, for $_shownCopies copies");
  }

  void setCopiesAPI(Map<String, dynamic> params, Function(bool, String) response) {
    final copiesParam = params["copies"];
    if (copiesParam == null) {
      response(false, "Missing 'copies' parameter");
      return;
    }
    if (copiesParam is! int) {
      response(false, "Invalid 'copies' parameter: must be an integer");
      return;
    }
    final copiesPerPrint = _copiesPerPrint ?? 1;
    setState(() => numPrints = (copiesParam / copiesPerPrint).ceil().clamp(1, widget.maxPrints));
    response(true, switch (_shownCopies) {
      final copies when copies < copiesParam => "Number of copies set to $copies, which is the maximum",
      final copies when copies > copiesParam => "Number of copies set to $copies, rounded up because copies are printed $copiesPerPrint at a time",
      final copies => "Number of copies set to $copies",
    });
  }

  @override
  void initState() {
    super.initState();
    pushActions();
  }

  @override
  void dispose() {
    popActions();
    super.dispose();
  }

  @override
  String get scopeName => "Print Dialog";

  @override
  Widget build(BuildContext context) {
    AppLocalizations localizations = AppLocalizations.of(context)!;
    final printing = getIt<PrintingManager>();
    final printedSize = printing.printSizeFor(printSize, isThreePhotoCollage: widget.isThreePhotoCollage);
    final copiesPerPrint = _copiesPerPrint;

    const textStyle = TextStyle(fontWeight: FontWeight.w500, fontSize: 18, height: 1);

    return ModalDialog(
      title: localizations.printDialogTitle,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                localizations.printDialogSizeSetting,
                style: textStyle,
              ),
              const SizedBox(width: 12),
              PrintSizeChoice(
                choices: _choices,
                printSize: printSize,
                onChanged: _setPrintSize,
              ),
            ],
          ),
          const SizedBox(height: 16.0),
          Text(
            localizations.printDialogNumberOfPrints(_shownCopies),
            textAlign: TextAlign.left,
            style: textStyle,
          ),
          if (copiesPerPrint != null && copiesPerPrint > 1)
            Text(
              localizations.printDialogCopiesAtATime(copiesPerPrint),
              textAlign: TextAlign.left,
            ),
          const SizedBox(height: 16.0),
          Material(
            color: Colors.transparent,
            child: Slider(
              activeColor: FluentTheme.of(context).accentColor,
              value: numPrints.toDouble(),
              min: 1,
              max: widget.maxPrints.toDouble(),
              divisions: widget.maxPrints - 1,
              label: _shownCopies.toString(),
              onChanged: (value) {
                setState(() => numPrints = value.round());
              },
            ),
          ),
        ],
      ),
      actions: [
        PhotoBoothOutlinedButton(
          title: localizations.genericCancelButton,
          onPressed: widget.onCancel,
        ),
        PhotoBoothFilledButton(
          title: localizations.genericPrintButton,
          icon: LucideIcons.printer,
          onPressed: () => widget.onPrintPressed(printedSize, numPrints),
        ),
      ],
      dialogType: ModalDialogType.input,
    );
  }

}

class PrintSizeChoice extends StatelessWidget {

  final List<PrintSize> choices;
  final PrintSize printSize;
  final ValueChanged<PrintSize> onChanged;

  const PrintSizeChoice({super.key, required this.choices, required this.printSize, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<PrintSize>(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith<Color>(
          (states) {
              if (states.contains(WidgetState.selected)) {
                return FluentTheme.of(context).accentColor;
              }
              return Colors.transparent;
            },
        ),
        iconColor: WidgetStateProperty.all(Colors.white)
      ),
      segments: [
        for (final size in choices)
          ButtonSegment<PrintSize>(
            value: size,
            label: Text(switch (size) {
              PrintSize.normal || PrintSize.split => 'Normal',
              PrintSize.small => 'Small',
              PrintSize.tiny => 'Tiny',
            }),
          ),
      ],
      selected: {printSize},
      onSelectionChanged: (newSelection) {
        // By default there is only a single segment that can be
        // selected at one time, so its value is always the first
        // item in the selected set.
        onChanged(newSelection.first);
      },
    );
  }

}
