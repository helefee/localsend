import 'dart:async';

import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/pages/chat/chat_home_state.dart';
import 'package:localsend_app/pages/chat/chat_list_view.dart';
import 'package:localsend_app/pages/device_details_page.dart';
import 'package:localsend_app/pages/home_page.dart';
import 'package:localsend_app/provider/chat/chat_send.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_app/util/native/file_picker.dart';
import 'package:localsend_app/widget/chat/attach_button.dart';
import 'package:localsend_app/widget/chat/message_bubble.dart';
import 'package:localsend_app/widget/chat/pending_selection_bar.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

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
      conversations.dispatch(OpenConversationAction(widget.peerKey, device: widget.device));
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
    return findChatDevice(ref.watch(chatNearbyDevicesProvider), widget.peerKey) ?? widget.device;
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

  /// Picks with the attach menu and sends the picked items right away.
  /// Messages and files are sent as separate sessions, see [sendSelectionFromChat].
  Future<void> _attach(Device device, FilePickerOption option) async {
    final files = await collectPicked(ref, () => ref.global.dispatchAsync(PickFileAction(option: option, context: context)));
    if (files.isEmpty) {
      return;
    }
    await sendSelectionFromChat(ref, device, files);
  }

  void _sendPending(Device device) {
    final files = takePendingSelection(ref);
    unawaited(sendSelectionFromChat(ref, device, files));
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(conversationProvider);
    final conversation = chat.conversations[widget.peerKey];
    final messages = chat.messagesOf(widget.peerKey);
    final device = _findDevice();
    final alias = conversationTitle(widget.peerKey, conversation?.alias ?? device?.alias ?? widget.peerKey);
    final deviceType = conversation?.deviceType ?? device?.deviceType ?? DeviceType.desktop;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(conversationIcon(widget.peerKey, deviceType)),
            const SizedBox(width: 10),
            Expanded(child: Text(alias, overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          if (device != null)
            IconButton(
              tooltip: t.chatPage.deviceInfo,
              icon: const Icon(Icons.info_outline),
              onPressed: () async => await context.push(() => DeviceDetailsPage(device: device)),
            ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[messages.length - 1 - index];
                      return MessageBubble(key: ValueKey(message.id), message: message, device: device);
                    },
                  ),
                ),
                const Divider(height: 1),
                if (device == null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(widget.peerKey == legacyPeerKey ? t.chatPage.legacy.hint : t.chatPage.offline, textAlign: TextAlign.center),
                  )
                else ...[
                  PendingSelectionBar(
                    actionLabel: t.chatPage.pending.sendHere,
                    actionIcon: Icons.send,
                    onAction: (_) => _sendPending(device),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                    child: Row(
                      children: [
                        AttachButton(
                          key: const ValueKey('chat-attach'),
                          onSelected: (option) async => await _attach(device, option),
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
              ],
            ),
            if (device != null && ref.watch(chatDropHoverProvider)) _DropHint(alias: alias),
          ],
        ),
      ),
    );
  }
}

/// Shown while files are dragged over the window (see [chatDropHoverProvider]),
/// also when this page has been pushed on top of the home page (narrow window).
class _DropHint extends StatelessWidget {
  final String alias;

  const _DropHint({required this.alias});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.file_download, size: 96),
              const SizedBox(height: 24),
              Text(
                t.chatPage.dropToSend(alias: alias),
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
