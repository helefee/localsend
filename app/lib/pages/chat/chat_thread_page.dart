import 'dart:async';

import 'package:collection/collection.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/pages/chat/chat_list_view.dart';
import 'package:localsend_app/provider/chat/chat_send.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_app/util/native/channel/android_channel.dart' as android_channel;
import 'package:localsend_app/util/native/cross_file_converters.dart';
import 'package:localsend_app/widget/chat/message_bubble.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:logging/logging.dart';
import 'package:refena_flutter/refena_flutter.dart';

final _logger = Logger('ChatThreadPage');

/// The timeline of one conversation with an input bar.
class ChatThreadPage extends StatefulWidget {
  final String peerKey;

  /// The device to send to when it has been picked from the nearby devices.
  final Device? device;

  const ChatThreadPage({required this.peerKey, this.device, super.key});

  @override
  State<ChatThreadPage> createState() => _ChatThreadPageState();
}

class _ChatThreadPageState extends State<ChatThreadPage> with Refena {
  final _textController = TextEditingController();
  Dispatcher<ConversationService, ChatState>? _conversations;
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    ensureRef((ref) {
      final conversations = ref.redux(conversationProvider);
      _conversations = conversations;
      conversations.dispatch(OpenConversationAction(widget.peerKey));
    });
  }

  @override
  void dispose() {
    final conversations = _conversations;
    if (conversations != null) {
      // The widget tree is locked during dispose, so the listeners are notified afterwards.
      // Another conversation may have been opened in the meantime (two-pane layout).
      scheduleMicrotask(() {
        if (conversations.notifier.state.openPeerKey == widget.peerKey) {
          conversations.dispatch(OpenConversationAction(null));
        }
      });
    }
    _textController.dispose();
    super.dispose();
  }

  Device? _findDevice() {
    final nearby = ref.watch(chatNearbyDevicesProvider);
    return nearby.values.firstWhereOrNull((d) => peerKeyOf(fingerprint: d.fingerprint, ip: d.ip) == widget.peerKey) ?? widget.device;
  }

  Future<void> _sendText(Device device) async {
    final text = _textController.text;
    if (text.trim().isEmpty) {
      return;
    }
    _textController.clear();
    setState(() => _hasText = false);
    await sendTextFromChat(ref, device, text);
  }

  Future<void> _sendFiles(Device device) async {
    final List<CrossFile> files;
    try {
      files = await _pickFiles();
    } catch (e) {
      if (e is PlatformException && e.code == 'CANCELED') {
        return;
      }
      _logger.warning('Failed to pick files', e);
      return;
    }
    await sendFilesFromChat(ref, device, files);
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(conversationProvider);
    final conversation = chat.conversations[widget.peerKey];
    final messages = chat.messagesOf(widget.peerKey);
    final device = _findDevice();
    final alias = conversation?.alias ?? device?.alias ?? widget.peerKey;
    final deviceType = conversation?.deviceType ?? device?.deviceType ?? DeviceType.desktop;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(deviceType.icon),
            const SizedBox(width: 10),
            Expanded(child: Text(alias, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                reverse: true,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final message = messages[messages.length - 1 - index];
                  return MessageBubble(key: ValueKey(message.id), message: message);
                },
              ),
            ),
            const Divider(height: 1),
            if (device == null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(t.chatPage.offline, textAlign: TextAlign.center),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: t.chatPage.attach,
                      icon: const Icon(Icons.attach_file),
                      onPressed: () async => await _sendFiles(device),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        minLines: 1,
                        maxLines: 5,
                        textInputAction: TextInputAction.send,
                        decoration: InputDecoration(
                          hintText: t.chatPage.inputHint,
                          border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
                          isDense: true,
                        ),
                        onChanged: (value) {
                          final hasText = value.trim().isNotEmpty;
                          if (hasText != _hasText) {
                            setState(() => _hasText = hasText);
                          }
                        },
                        onSubmitted: (_) async => await _sendText(device),
                      ),
                    ),
                    IconButton(
                      tooltip: t.chatPage.send,
                      icon: const Icon(Icons.send),
                      onPressed: _hasText ? () async => await _sendText(device) : null,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<List<CrossFile>> _pickFiles() async {
  if (defaultTargetPlatform == TargetPlatform.android) {
    final result = await android_channel.pickFilesAndroid();
    if (result == null) {
      return [];
    }
    return [for (final file in result) await CrossFileConverters.convertFileInfo(file)];
  }
  final result = await openFiles();
  return [for (final file in result) await CrossFileConverters.convertXFile(file)];
}
