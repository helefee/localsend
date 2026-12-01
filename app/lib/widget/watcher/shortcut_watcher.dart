import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/pages/chat/chat_navigation.dart';
import 'package:localsend_app/pages/chat/chat_share_page.dart';
import 'package:localsend_app/pages/home_page.dart';
import 'package:localsend_app/pages/home_page_controller.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/util/native/exit_helper.dart';
import 'package:localsend_app/util/native/file_picker.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

class ShortcutWatcher extends StatelessWidget {
  final Widget child;

  const ShortcutWatcher({required this.child});

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: {
        // LogicalKeySet requires an exact pressed-key match, which fails with Num Lock enabled on Linux.
        // https://github.com/localsend/localsend/issues/3481
        // The select button on AndroidTV needs this to work
        SingleActivator(LogicalKeyboardKey.select): const ActivateIntent(),

        // Add Control+Q binding for Linux
        // https://github.com/localsend/localsend/issues/194
        if (checkPlatform([TargetPlatform.linux])) SingleActivator(LogicalKeyboardKey.keyQ, control: true): _ExitAppIntent(),
        // Add Control+, to open settings for macOS
        if (checkPlatform([TargetPlatform.macOS])) SingleActivator(LogicalKeyboardKey.comma, meta: true): _OpenSettingsIntent(),

        SingleActivator(LogicalKeyboardKey.escape): _PopPageIntent(),

        // Control+V and Command+V
        SingleActivator(LogicalKeyboardKey.keyV, control: true): _PasteIntent(),
        SingleActivator(LogicalKeyboardKey.keyV, meta: true): _PasteIntent(),
      },
      child: Actions(
        actions: {
          _ExitAppIntent: CallbackAction(onInvoke: (_) => exitApp()),
          _PopPageIntent: CallbackAction(onInvoke: (_) async => Navigator.of(Routerino.context).maybePop()),
          _PasteIntent: CallbackAction(
            onInvoke: (_) async {
              await context.global.dispatchAsync(PickFileAction(option: FilePickerOption.clipboard, context: context));
              if (context.mounted) {
                // The pasted items are pending: an open conversation offers "Send here", otherwise "Send to…" asks for the device.
                final ref = context.ref;
                final chatOpen =
                    ref.read(conversationProvider).openPeerKey != null && ref.read(homePageControllerProvider).currentTab == HomeTab.chats;
                if (!chatOpen && ref.read(selectedSendingFilesProvider).isNotEmpty) {
                  await showSendTargets(ref);
                }
              }
              return null;
            },
          ),
          _OpenSettingsIntent: CallbackAction(
            onInvoke: (_) async {
              openSettings(context.ref);
              return null;
            },
          ),
        },
        child: child,
      ),
    );
  }
}

class _ExitAppIntent extends Intent {}

class _PopPageIntent extends Intent {}

class _PasteIntent extends Intent {}

class _OpenSettingsIntent extends Intent {}
