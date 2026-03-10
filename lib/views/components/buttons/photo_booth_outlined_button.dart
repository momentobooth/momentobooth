import 'package:fluent_ui/fluent_ui.dart';
import 'package:momento_booth/extensions/build_context_extension.dart';
import 'package:momento_booth/views/components/buttons/photo_booth_button.dart';

class PhotoBoothOutlinedButton extends StatelessWidget implements PhotoBoothButton {

  @override
  final String title;
  @override
  final IconData? icon;
  @override
  final VoidCallback? onPressed;

  const PhotoBoothOutlinedButton({
    super.key,
    required this.title,
    this.icon,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: OutlinedButton(
        onPressed: onPressed,
        style: context.theme.dialogTheme.buttonStyle,
        child: Row(
          children: [
            if (icon != null)
              Padding(
                padding: const EdgeInsets.only(right: 12.0),
                child: Icon(icon, size: 24.0),
              ),
            Text(title),
          ],
        ),
      ),
    );
  }

}
