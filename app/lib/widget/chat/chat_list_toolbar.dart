import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/widget/chat/scan_button.dart';
import 'package:localsend_app/widget/dialogs/address_input_dialog.dart';
import 'package:localsend_app/widget/dialogs/favorite_dialog.dart';
import 'package:localsend_isolates/model/device.dart';

/// The bottom bar of the chat list: settings, scan, manual address and favorites.
/// All buttons are the same [IconButton] size and sit on one left-aligned row.
class ChatListToolbar extends StatelessWidget {
  /// Whether settings is shown in the detail pane (wide layout).
  final bool settingsSelected;
  final VoidCallback onSettings;

  /// Called when a device is picked from the address or favorites dialog.
  final void Function(String peerKey, Device? device) onOpenDevice;

  const ChatListToolbar({
    required this.settingsSelected,
    required this.onSettings,
    required this.onOpenDevice,
    super.key,
  });

  Future<void> _openFromDialog(BuildContext context, Widget dialog) async {
    final device = await showDialog<Device?>(context: context, builder: (_) => dialog);
    if (device != null) {
      onOpenDevice(peerKeyOf(fingerprint: device.fingerprint, ip: device.ip), device);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const ValueKey('chat-list-toolbar'),
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(height: 1),
          SafeArea(
            top: false,
            child: SizedBox(
              height: kMinInteractiveDimension,
              child: Row(
                children: [
                  IconButton(
                    key: const ValueKey('toolbar-settings'),
                    tooltip: t.chatPage.toolbar.settings,
                    isSelected: settingsSelected,
                    icon: const Icon(Icons.settings),
                    onPressed: onSettings,
                  ),
                  ScanButton(tooltip: t.chatPage.toolbar.scan),
                  IconButton(
                    tooltip: t.chatPage.toolbar.manualAddress,
                    icon: const Icon(Icons.ads_click),
                    onPressed: () async => await _openFromDialog(context, const AddressInputDialog()),
                  ),
                  IconButton(
                    tooltip: t.chatPage.toolbar.favorites,
                    icon: const Icon(Icons.favorite_border),
                    onPressed: () async => await _openFromDialog(context, const FavoritesDialog()),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
