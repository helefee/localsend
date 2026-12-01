import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/pages/chat/chat_home_state.dart';
import 'package:localsend_app/pages/selected_files_page.dart';
import 'package:localsend_app/provider/chat/chat_send.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/util/file_type_ext.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

/// The pending selection: items that have been shared, pasted or dropped but not sent yet.
/// Shown on top of the chat list ("Send to…") and above the composer of a conversation ("Send here").
/// Hidden while nothing is pending.
class PendingSelectionBar extends StatelessWidget {
  /// The label of the main button, e.g. "Send here".
  final String actionLabel;
  final IconData actionIcon;

  /// Called with the context of the bar when the main button is pressed.
  final void Function(BuildContext context) onAction;

  const PendingSelectionBar({
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final files = context.ref.watch(selectedSendingFilesProvider);
    if (files.isEmpty) {
      return const SizedBox.shrink();
    }
    final colors = Theme.of(context).colorScheme;
    return Card(
      key: const ValueKey('pending-selection'),
      margin: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      color: colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            Icon(files.length == 1 ? files.first.fileType.icon : Icons.inventory_2_outlined, color: colors.onSecondaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                onTap: () async => await context.push(() => const SelectedFilesPage()),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(t.chatPage.pending.title, style: Theme.of(context).textTheme.titleSmall),
                    Text(
                      files.length == 1
                          ? _nameOf(files.first)
                          : t.chatPage.pending.summary(count: files.length, size: totalSizeOf(files).asReadableFileSize),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: t.chatPage.pending.clear,
              icon: const Icon(Icons.close),
              onPressed: () => context.ref.redux(selectedSendingFilesProvider).dispatch(ClearSelectionAction()),
            ),
            FilledButton.icon(
              onPressed: () => onAction(context),
              icon: Icon(actionIcon, size: 18),
              label: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

/// A text message shows its text, a file its name.
String _nameOf(CrossFile file) => isMessageCrossFile(file) ? utf8.decode(file.bytes!) : file.name;
