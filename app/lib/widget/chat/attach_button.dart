import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/native/file_picker.dart';

/// The attach menu of the chat composer and of "Send to…":
/// files, folder, media, text, clipboard (and apps on Android).
/// Replaces the selection pane of the former send tab.
class AttachButton extends StatelessWidget {
  final Future<void> Function(FilePickerOption option) onSelected;

  /// Defaults to [FilePickerOption.getOptionsForPlatform].
  final List<FilePickerOption>? options;
  final Widget icon;
  final String? tooltip;

  const AttachButton({
    required this.onSelected,
    this.options,
    this.icon = const Icon(Icons.add_circle_outline),
    this.tooltip,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final options = this.options ?? FilePickerOption.getOptionsForPlatform();
    return PopupMenuButton<FilePickerOption>(
      tooltip: tooltip ?? t.chatPage.attach,
      icon: icon,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final option in options)
          PopupMenuItem(
            value: option,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(option.icon),
                const SizedBox(width: 12),
                Text(option.label),
              ],
            ),
          ),
      ],
    );
  }
}
