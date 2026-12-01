import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/pages/tabs/settings_tab.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// The body of the settings pane or page.
/// Tests replace it so they do not have to start the settings view model.
final chatSettingsBodyProvider = ViewProvider<Widget>((ref) => const SettingsTab(showHeader: false));

/// Settings as a full page (narrow layout): opened from the chat list toolbar.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsTab.title)),
      body: context.ref.watch(chatSettingsBodyProvider),
    );
  }
}

/// Settings in the detail pane of the two-pane layout.
/// [onClose] (and tapping a conversation, or the settings button again) returns to the chats.
class ChatSettingsPane extends StatelessWidget {
  final VoidCallback onClose;

  const ChatSettingsPane({required this.onClose, super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('chat-settings-pane'),
      appBar: AppBar(
        leading: IconButton(
          tooltip: t.general.close,
          icon: const Icon(Icons.close),
          onPressed: onClose,
        ),
        title: Text(t.settingsTab.title),
      ),
      body: context.ref.watch(chatSettingsBodyProvider),
    );
  }
}
