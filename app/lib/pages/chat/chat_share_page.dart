import 'dart:async';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/pages/chat/chat_list_view.dart';
import 'package:localsend_app/pages/chat/chat_navigation.dart';
import 'package:localsend_app/pages/home_page.dart';
import 'package:localsend_app/pages/home_page_controller.dart';
import 'package:localsend_app/provider/chat/chat_send.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_app/util/file_type_ext.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

/// Opens the [ChatSharePage] for files from outside of the app
/// (share intent, command line arguments, files dropped on the dock icon).
Future<void> openChatSharePage(Ref ref, List<CrossFile> files) async {
  if (files.isEmpty) {
    return;
  }
  ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(HomeTab.chats));
  await Routerino.context.push(() => ChatSharePage(files: files));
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

/// "Send to…": picks the conversation that receives shared files.
/// The files are sent from the chat, so the transfer shows up as a bubble.
class ChatSharePage extends StatelessWidget {
  final List<CrossFile> files;

  const ChatSharePage({required this.files, super.key});

  void _sendTo(BuildContext context, ShareTarget target) {
    final ref = context.ref;
    context.pop();
    showConversation(ref, peerKey: target.peerKey, device: target.device);
    unawaited(sendSelectionFromChat(ref, target.device, files));
  }

  void _openSendTab(BuildContext context) {
    final ref = context.ref;
    ref.redux(selectedSendingFilesProvider).dispatch(AddCrossFilesAction(files));
    ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(HomeTab.send));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.ref.watch(conversationProvider);
    final targets = shareTargetsOf(context.ref.watch(chatNearbyDevicesProvider), chat);

    return Scaffold(
      appBar: AppBar(title: Text(t.chatPage.share.title)),
      body: SafeArea(
        child: ListView(
          children: [
            _Summary(files: files),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text(t.chatPage.nearby, style: Theme.of(context).textTheme.titleSmall),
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
              ListTile(
                leading: CircleAvatar(child: Icon(target.device.deviceType.icon)),
                title: Text(target.alias, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: target.device.deviceModel == null ? null : Text(target.device.deviceModel!),
                trailing: const Icon(Icons.send),
                onTap: () => _sendTo(context, target),
              ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.tune),
              title: Text(t.chatPage.share.openSendTab),
              subtitle: Text(t.chatPage.share.openSendTabHint),
              onTap: () => _openSendTab(context),
            ),
          ],
        ),
      ),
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
    final totalSize = others.fold(0, (sum, f) => sum + f.size);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final message in messages)
          ListTile(
            leading: const Icon(Icons.subject),
            title: Text(utf8.decode(message.bytes!), maxLines: 3, overflow: TextOverflow.ellipsis),
          ),
        if (others.length == 1)
          ListTile(
            leading: Icon(others.first.fileType.icon),
            title: Text(others.first.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(others.first.size.asReadableFileSize),
          )
        else if (others.length > 1)
          ListTile(
            leading: const Icon(Icons.folder_copy_outlined),
            title: Text(t.chatPage.fileCount(count: others.length)),
            subtitle: Text(totalSize.asReadableFileSize),
          ),
      ],
    );
  }
}
