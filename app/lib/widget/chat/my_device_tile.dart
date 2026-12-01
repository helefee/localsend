import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/pages/chat/chat_home_state.dart';
import 'package:localsend_app/pages/home_page.dart';
import 'package:localsend_app/pages/home_page_controller.dart';
import 'package:localsend_app/pages/receive_history_page.dart';
import 'package:localsend_app/pages/web_share_page.dart';
import 'package:localsend_app/provider/network/server/server_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_app/util/ip_helper.dart';
import 'package:localsend_app/util/ui/snackbar.dart';
import 'package:localsend_app/widget/dialogs/quick_save_from_favorites_notice.dart';
import 'package:localsend_app/widget/dialogs/quick_save_notice.dart';
import 'package:localsend_app/widget/responsive_builder.dart';
import 'package:refena_flutter/addons.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

/// The identity of this device on top of the chat list: name, visible number (#ip suffix), receive status.
/// Tapping opens the [ReceiveSettingsPanel] (formerly the receive tab).
class MyDeviceTile extends StatelessWidget {
  const MyDeviceTile({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.ref.watch(chatIdentityProvider);
    final colors = Theme.of(context).colorScheme;
    final ids = me.localIps.map((ip) => '#${ip.visualId}').toSet().join(' ');
    final status = me.receiving ? t.chatPage.me.ready : t.chatPage.me.off;
    return ListTile(
      key: const ValueKey('my-device'),
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          CircleAvatar(
            backgroundColor: colors.primaryContainer,
            foregroundColor: colors.onPrimaryContainer,
            child: Icon(me.deviceType.icon),
          ),
          Positioned(
            right: -1,
            bottom: -1,
            child: _StatusDot(online: me.receiving),
          ),
        ],
      ),
      title: Text(
        me.alias,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      subtitle: Text([if (me.receiving && ids.isNotEmpty) ids, status].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (me.quickSave || me.quickSaveFromFavorites)
            Tooltip(
              message: me.quickSave ? t.general.quickSave : t.general.quickSaveFromFavorites,
              child: Icon(Icons.bolt, color: colors.primary),
            ),
          const Icon(Icons.tune),
        ],
      ),
      onTap: () async => await ReceiveSettingsPanel.open(context),
    );
  }
}

class _StatusDot extends StatelessWidget {
  final bool online;

  const _StatusDot({required this.online});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: online ? Colors.green : Theme.of(context).colorScheme.outline,
        shape: BoxShape.circle,
        border: Border.all(color: Theme.of(context).colorScheme.surface, width: 2),
      ),
    );
  }
}

/// Everything of the former receive tab: receive on/off, addresses and port, quick save,
/// receiving from a browser and the full receive history.
class ReceiveSettingsPanel extends StatelessWidget {
  const ReceiveSettingsPanel({super.key});

  /// A bottom sheet on phones, a dialog on larger screens.
  static Future<void> open(BuildContext context) async {
    if (SizingInformation(MediaQuery.sizeOf(context).width).isMobile) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => const SafeArea(child: ReceiveSettingsPanel()),
      );
    } else {
      await showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: ReceiveSettingsPanel(),
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ref = context.ref;
    final me = ref.watch(chatIdentityProvider);
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: Icon(me.deviceType.icon, size: 32),
            title: Text(me.alias, style: Theme.of(context).textTheme.titleLarge),
            subtitle: Text(t.chatPage.me.receiveSettings),
          ),
          const Divider(),
          SwitchListTile(
            key: const ValueKey('receive-switch'),
            secondary: const Icon(Icons.wifi),
            title: Text(t.chatPage.me.receiving),
            subtitle: Text(t.chatPage.me.receivingHint),
            value: me.receiving,
            onChanged: (on) async {
              try {
                if (on) {
                  await ref.notifier(serverProvider).startServerFromSettings();
                } else {
                  await ref.notifier(serverProvider).stopServer();
                }
              } catch (e) {
                if (context.mounted) {
                  context.showSnackBar(e.toString());
                }
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.lan_outlined),
            title: Text(t.chatPage.me.addresses),
            subtitle: me.localIps.isEmpty ? Text(t.general.unknown) : SelectableText(me.localIps.join('\n')),
            trailing: Text(
              '${t.chatPage.me.port} ${me.port ?? '-'}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.bolt),
            title: Text(t.general.quickSave),
            value: me.quickSave,
            onChanged: (on) async {
              await ref.notifier(settingsProvider).setQuickSave(on);
              if (on) {
                await ref.notifier(settingsProvider).setQuickSaveFromFavorites(false);
                if (context.mounted) {
                  await QuickSaveNotice.open(context);
                }
              }
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.favorite_border),
            title: Text(t.general.quickSaveFromFavorites),
            value: me.quickSaveFromFavorites,
            onChanged: (on) async {
              await ref.notifier(settingsProvider).setQuickSaveFromFavorites(on);
              if (on) {
                await ref.notifier(settingsProvider).setQuickSave(false);
                if (context.mounted) {
                  await QuickSaveFromFavoritesNotice.open(context);
                }
              }
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(t.chatPage.me.receiveViaLink),
            onTap: () async {
              context.pop();
              await ref.global.dispatchAsync(NavigateAction.push(const WebSharePage()));
            },
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: Text(t.receiveHistoryPage.title),
            onTap: () async {
              context.pop();
              await ref.global.dispatchAsync(NavigateAction.push(const ReceiveHistoryPage()));
            },
          ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(t.chatPage.me.editName),
            onTap: () {
              context.pop();
              ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(HomeTab.settings));
            },
          ),
        ],
      ),
    );
  }
}
