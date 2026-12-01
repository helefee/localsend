import 'dart:async';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/pages/chat/chat_home_state.dart';
import 'package:localsend_app/pages/chat/chat_list_view.dart';
import 'package:localsend_app/pages/chat/chat_navigation.dart';
import 'package:localsend_app/pages/home_page.dart';
import 'package:localsend_app/pages/home_page_controller.dart';
import 'package:localsend_app/pages/selected_files_page.dart';
import 'package:localsend_app/pages/web_share_page.dart';
import 'package:localsend_app/provider/chat/chat_send.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_app/util/file_type_ext.dart';
import 'package:localsend_app/util/native/file_picker.dart';
import 'package:localsend_app/util/ui/snackbar.dart';
import 'package:localsend_app/widget/chat/attach_button.dart';
import 'package:localsend_app/widget/chat/scan_button.dart';
import 'package:localsend_app/widget/dialogs/address_input_dialog.dart';
import 'package:localsend_app/widget/dialogs/favorite_dialog.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

/// Adds [files] from outside of the app (share intent, command line arguments, files dropped on the dock icon)
/// to the pending selection and opens the [ChatSharePage].
/// Backing out keeps the files as pending selection, see [PendingSelectionBar].
Future<void> openChatSharePage(Ref ref, List<CrossFile> files) async {
  if (files.isEmpty) {
    return;
  }
  ref.redux(selectedSendingFilesProvider).dispatch(AddCrossFilesAction(files));
  await showSendTargets(ref);
}

/// Shows the chats tab and opens the [ChatSharePage] for the pending selection, unless it is open already.
Future<void> showSendTargets(Ref ref) async {
  ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(HomeTab.chats));
  if (ChatSharePage.isOpen) {
    return;
  }
  await Routerino.context.push(() => const ChatSharePage());
}

/// A nearby device, with the alias of its conversation if there is one.
class ShareTarget {
  final String peerKey;
  final Device device;
  final String alias;
  final DateTime? lastActivity;

  const ShareTarget({required this.peerKey, required this.device, required this.alias, required this.lastActivity});
}

/// The nearby devices to share with: devices with a conversation first (latest activity first), then by alias.
List<ShareTarget> shareTargetsOf(Map<String, Device> nearby, ChatState chat) {
  final targets = [
    for (final device in nearby.values)
      () {
        final peerKey = peerKeyOf(fingerprint: device.fingerprint, ip: device.ip);
        final conversation = chat.conversations[peerKey];
        return ShareTarget(
          peerKey: peerKey,
          device: device,
          alias: conversation?.alias ?? device.alias,
          lastActivity: conversation?.lastActivity,
        );
      }(),
  ];
  return targets.sorted((a, b) {
    final aTime = a.lastActivity;
    final bTime = b.lastActivity;
    if (aTime != null && bTime != null) {
      return bTime.compareTo(aTime);
    }
    if (aTime != null || bTime != null) {
      return aTime != null ? -1 : 1;
    }
    return a.alias.toLowerCase().compareTo(b.alias.toLowerCase());
  });
}

/// "Send to…": picks the conversation(s) that receive the pending selection
/// (shared or dropped items, or items added here with the attach menu).
/// The files are sent from the chat, so each transfer shows up as a bubble.
/// Replaces the send tab: several devices (former "multiple recipients"), manual address, favorites and share via link.
/// Backing out keeps the items as pending selection.
class ChatSharePage extends StatefulWidget {
  const ChatSharePage({super.key});

  static int _openCount = 0;

  /// Whether a [ChatSharePage] is shown, so dropped or pasted items do not open a second one.
  static bool get isOpen => _openCount > 0;

  @override
  State<ChatSharePage> createState() => _ChatSharePageState();
}

class _ChatSharePageState extends State<ChatSharePage> {
  /// Whether several devices can be checked (former "multiple recipients" send mode).
  bool _multiple = false;
  final Set<String> _checked = {};

  @override
  void initState() {
    super.initState();
    ChatSharePage._openCount++;
  }

  @override
  void dispose() {
    ChatSharePage._openCount--;
    super.dispose();
  }

  void _sendTo(ShareTarget target) {
    _sendToDevice(target.peerKey, target.device);
  }

  void _sendToDevice(String peerKey, Device device) {
    final ref = context.ref;
    final files = takePendingSelection(ref);
    if (files.isEmpty) {
      return;
    }
    context.pop();
    showConversation(ref, peerKey: peerKey, device: device);
    unawaited(sendSelectionFromChat(ref, device, files));
  }

  void _sendToChecked(List<ShareTarget> targets) {
    final ref = context.ref;
    final devices = targets.where((t) => _checked.contains(t.peerKey)).map((t) => t.device).toList();
    if (devices.isEmpty) {
      return;
    }
    final files = takePendingSelection(ref);
    if (files.isEmpty) {
      return;
    }
    for (final device in devices) {
      unawaited(sendSelectionFromChat(ref, device, files));
    }
    context.showSnackBar(t.chatPage.share.sendingToCount(count: devices.length));
    context.pop();
  }

  Future<void> _pickDevice(Widget dialog) async {
    final device = await showDialog<Device?>(context: context, builder: (_) => dialog);
    if (device != null && mounted) {
      _sendToDevice(peerKeyOf(fingerprint: device.fingerprint, ip: device.ip), device);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ref = context.ref;
    final files = ref.watch(selectedSendingFilesProvider);
    final chat = ref.watch(conversationProvider);
    final targets = shareTargetsOf(ref.watch(chatNearbyDevicesProvider), chat);
    final hasFiles = files.isNotEmpty;
    final checkedCount = targets.where((t) => _checked.contains(t.peerKey)).length;

    return Scaffold(
      appBar: AppBar(title: Text(t.chatPage.share.title)),
      body: SafeArea(
        child: ListView(
          children: [
            if (hasFiles)
              _Summary(files: files)
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(t.chatPage.share.nothing),
              ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: AttachButton(
                  key: const ValueKey('share-attach'),
                  icon: const Icon(Icons.add),
                  tooltip: t.general.add,
                  onSelected: (option) async => await ref.global.dispatchAsync(PickFileAction(option: option, context: context)),
                ),
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
              child: Row(
                children: [
                  Expanded(child: Text(t.chatPage.nearby, style: Theme.of(context).textTheme.titleSmall)),
                  const ScanButton(),
                  IconButton(
                    key: const ValueKey('share-multiple'),
                    tooltip: t.chatPage.share.selectSeveral,
                    isSelected: _multiple,
                    icon: const Icon(Icons.checklist),
                    onPressed: () => setState(() {
                      _multiple = !_multiple;
                      _checked.clear();
                    }),
                  ),
                ],
              ),
            ),
            if (targets.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 16),
                    Expanded(child: Text(t.chatPage.share.searching)),
                  ],
                ),
              ),
            for (final target in targets)
              if (_multiple)
                CheckboxListTile(
                  secondary: CircleAvatar(child: Icon(target.device.deviceType.icon)),
                  title: Text(target.alias, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: target.device.deviceModel == null ? null : Text(target.device.deviceModel!),
                  value: _checked.contains(target.peerKey),
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      _checked.add(target.peerKey);
                    } else {
                      _checked.remove(target.peerKey);
                    }
                  }),
                )
              else
                ListTile(
                  leading: CircleAvatar(child: Icon(target.device.deviceType.icon)),
                  title: Text(target.alias, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: target.device.deviceModel == null ? null : Text(target.device.deviceModel!),
                  trailing: const Icon(Icons.send),
                  enabled: hasFiles,
                  onTap: () => _sendTo(target),
                ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text(t.chatPage.share.other, style: Theme.of(context).textTheme.titleSmall),
            ),
            ListTile(
              leading: const Icon(Icons.ads_click),
              title: Text(t.sendTab.manualSending),
              enabled: hasFiles,
              onTap: () async => await _pickDevice(const AddressInputDialog()),
            ),
            ListTile(
              leading: const Icon(Icons.favorite),
              title: Text(t.dialogs.favoriteDialog.title),
              enabled: hasFiles,
              onTap: () async => await _pickDevice(const FavoritesDialog()),
            ),
            ListTile(
              leading: const Icon(Icons.link),
              title: Text(t.sendTab.sendModes.link),
              enabled: hasFiles,
              // The items stay pending: the link serves them while the page is open.
              onTap: () async => await context.push(() => WebSharePage(files: ref.read(selectedSendingFilesProvider))),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _multiple
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.icon(
                  key: const ValueKey('share-send-checked'),
                  onPressed: hasFiles && checkedCount > 0 ? () => _sendToChecked(targets) : null,
                  icon: const Icon(Icons.send),
                  label: Text(t.chatPage.share.sendToCount(count: checkedCount)),
                ),
              ),
            )
          : null,
    );
  }
}

class _Summary extends StatelessWidget {
  final List<CrossFile> files;

  const _Summary({required this.files});

  @override
  Widget build(BuildContext context) {
    final messages = files.where(isMessageCrossFile).toList();
    final others = files.whereNot(isMessageCrossFile).toList();
    final totalSize = totalSizeOf(others);
    Future<void> edit() async => await context.push(() => const SelectedFilesPage());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final message in messages)
          ListTile(
            leading: const Icon(Icons.subject),
            title: Text(utf8.decode(message.bytes!), maxLines: 3, overflow: TextOverflow.ellipsis),
            onTap: edit,
          ),
        if (others.length == 1)
          ListTile(
            leading: Icon(others.first.fileType.icon),
            title: Text(others.first.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(others.first.size.asReadableFileSize),
            trailing: const Icon(Icons.edit_outlined),
            onTap: edit,
          )
        else if (others.length > 1)
          ListTile(
            leading: const Icon(Icons.folder_copy_outlined),
            title: Text(t.chatPage.fileCount(count: others.length)),
            subtitle: Text(totalSize.asReadableFileSize),
            trailing: const Icon(Icons.edit_outlined),
            onTap: edit,
          ),
      ],
    );
  }
}
