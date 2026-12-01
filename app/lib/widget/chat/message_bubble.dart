import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/provider/chat/chat_send.dart';
import 'package:localsend_app/provider/file_transfer_provider.dart';
import 'package:localsend_app/provider/network/send_provider.dart';
import 'package:localsend_app/provider/network/server/server_provider.dart';
import 'package:localsend_app/util/file_type_ext.dart';
import 'package:localsend_app/util/native/open_file.dart';
import 'package:localsend_app/util/system_date_time_formatter.dart';
import 'package:localsend_app/util/ui/snackbar.dart';
import 'package:localsend_app/widget/dialogs/cancel_session_dialog.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/session_status.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

/// One message in the timeline of a conversation.
/// Outgoing messages are aligned to the end, incoming ones to the start.
class MessageBubble extends StatelessWidget {
  final ChatMessage message;

  /// The device of the conversation, needed to send a message again. Null if it is not nearby.
  final Device? device;

  const MessageBubble({required this.message, this.device, super.key});

  @override
  Widget build(BuildContext context) {
    final outgoing = message.direction == MessageDirection.outgoing;
    final colorScheme = Theme.of(context).colorScheme;
    final background = outgoing ? colorScheme.primaryContainer : colorScheme.surfaceContainerHighest;
    final foreground = outgoing ? colorScheme.onPrimaryContainer : colorScheme.onSurface;

    return Align(
      alignment: outgoing ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Card(
          color: background,
          elevation: 0,
          margin: const EdgeInsets.symmetric(vertical: 4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: foreground),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (message.senderAlias != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(message.senderAlias!, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: colorScheme.primary)),
                    ),
                  if (message.kind == MessageKind.text)
                    _TextContent(text: message.text ?? '')
                  else
                    for (final attachment in message.attachments) _AttachmentRow(message: message, attachment: attachment),
                  if (message.direction == MessageDirection.incoming && message.state == MessageState.waitingAccept && message.sessionId != null)
                    _RequestActions(sessionId: message.sessionId!),
                  _TransferActions(message: message, device: device),
                  const SizedBox(height: 4),
                  _Footer(message: message),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TextContent extends StatelessWidget {
  final String text;

  const _TextContent({required this.text});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: () async {
        await Clipboard.setData(ClipboardData(text: text));
        if (context.mounted) {
          context.showSnackBar(t.general.copiedToClipboard);
        }
      },
      child: SelectableText(text),
    );
  }
}

class _AttachmentRow extends StatelessWidget {
  final ChatMessage message;
  final ChatAttachment attachment;

  const _AttachmentRow({required this.message, required this.attachment});

  @override
  Widget build(BuildContext context) {
    final path = attachment.path;
    final canOpen = path != null && message.direction == MessageDirection.incoming && attachment.status == AttachmentStatus.finished;
    final skipped = attachment.status == AttachmentStatus.skipped;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: canOpen ? () async => await openFile(context, attachment.fileType, path) : null,
      child: Opacity(
        opacity: skipped ? 0.5 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Icon(attachment.fileType.icon, size: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(attachment.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                      attachment.size.asReadableFileSize,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (!message.state.isFinal && message.sessionId != null) _LiveProgress(sessionId: message.sessionId!, fileId: attachment.fileId),
                  ],
                ),
              ),
              if (attachment.status == AttachmentStatus.failed) const Icon(Icons.error_outline, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

/// The progress of a running transfer, read from [fileTransferProvider].
class _LiveProgress extends StatelessWidget {
  final String sessionId;
  final String fileId;

  const _LiveProgress({required this.sessionId, required this.fileId});

  @override
  Widget build(BuildContext context) {
    final progress = context.ref.watch(fileTransferProvider).getProgress(sessionId: sessionId, fileId: fileId);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: LinearProgressIndicator(value: progress == 0 ? null : progress, minHeight: 3),
    );
  }
}

/// The session id of the receive request that is waiting for a decision.
final waitingRequestIdProvider = ViewProvider<String?>((ref) {
  return ref.watch(
    serverProvider.select((s) {
      final session = s?.session;
      return session != null && session.status == SessionStatus.waiting ? session.sessionId : null;
    }),
  );
});

/// The sessions that can be canceled from the chat:
/// running send sessions and the receive session while files are being transferred.
final cancelableSessionsProvider = ViewProvider<Set<String>>((ref) {
  final sendSessions = ref.watch(sendProvider);
  final receivingId = ref.watch(
    serverProvider.select((s) {
      final session = s?.session;
      return session != null && session.status == SessionStatus.sending ? session.sessionId : null;
    }),
  );
  return {
    for (final session in sendSessions.values)
      if (session.status == SessionStatus.waiting || session.status == SessionStatus.sending) session.sessionId,
    ?receivingId,
  };
});

/// Cancel (running transfer) or send again (outgoing message that did not go through).
class _TransferActions extends StatelessWidget {
  final ChatMessage message;
  final Device? device;

  const _TransferActions({required this.message, required this.device});

  Future<void> _cancel(BuildContext context, String sessionId) async {
    if (message.state == MessageState.transferring) {
      final confirmed = await context.pushBottomSheet(() => const CancelSessionDialog());
      if (confirmed != true || !context.mounted) {
        return;
      }
    }
    final ref = context.ref;
    if (message.direction == MessageDirection.outgoing) {
      ref.notifier(sendProvider).cancelSession(sessionId);
      return;
    }
    final session = ref.read(serverProvider)?.session;
    if (session != null && session.sessionId == sessionId && session.status == SessionStatus.sending) {
      ref.notifier(serverProvider).cancelSession();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionId = message.sessionId;
    final Widget button;
    if (!message.state.isFinal) {
      if (sessionId == null || !context.ref.watch(cancelableSessionsProvider).contains(sessionId)) {
        return const SizedBox.shrink();
      }
      button = TextButton.icon(
        onPressed: () async => await _cancel(context, sessionId),
        icon: const Icon(Icons.close, size: 18),
        label: Text(t.general.cancel),
      );
    } else if (canResend(message)) {
      final target = device;
      button = TextButton.icon(
        onPressed: target == null
            ? null
            : () {
                if (!resendMessage(context.ref, target, message)) {
                  context.showSnackBar(t.chatPage.filesUnavailable);
                }
              },
        icon: const Icon(Icons.refresh, size: 18),
        label: Text(t.chatPage.resend),
      );
    } else {
      return const SizedBox.shrink();
    }
    return Align(alignment: AlignmentDirectional.centerEnd, child: button);
  }
}

/// Accept / decline buttons of an incoming request.
/// Shown only while the request is still waiting on the server.
class _RequestActions extends StatefulWidget {
  final String sessionId;

  const _RequestActions({required this.sessionId});

  @override
  State<_RequestActions> createState() => _RequestActionsState();
}

class _RequestActionsState extends State<_RequestActions> with Refena {
  bool _busy = false;

  void _expired() {
    if (mounted) {
      context.showSnackBar(t.chatPage.requestExpired);
    }
  }

  @override
  Widget build(BuildContext context) {
    final waitingId = ref.watch(waitingRequestIdProvider);
    if (waitingId != widget.sessionId) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        alignment: WrapAlignment.end,
        children: [
          IconButton(
            tooltip: t.receiveOptionsPage.title,
            icon: const Icon(Icons.tune),
            onPressed: _busy
                ? null
                : () {
                    if (!ref.notifier(serverProvider).openReceivePageFromChat(widget.sessionId)) {
                      _expired();
                    }
                  },
          ),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () {
                    if (!ref.notifier(serverProvider).declineRequestFromChat(widget.sessionId)) {
                      _expired();
                    }
                  },
            child: Text(t.general.decline),
          ),
          FilledButton(
            onPressed: _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    // May wait for a storage permission.
                    final accepted = await ref.notifier(serverProvider).acceptRequestFromChat(widget.sessionId);
                    if (!mounted) {
                      return;
                    }
                    setState(() => _busy = false);
                    if (!accepted) {
                      _expired();
                    }
                  },
            child: Text(t.general.accept),
          ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  final ChatMessage message;

  const _Footer({required this.message});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    final showState = message.kind == MessageKind.files || message.state != MessageState.done;
    final waitingForMe = message.direction == MessageDirection.incoming && message.state == MessageState.waitingAccept;
    return Wrap(
      spacing: 8,
      children: [
        Text(SystemDateTimeFormatter.dateTime(context, message.timestamp.toLocal()), style: style),
        if (message.kind == MessageKind.files && message.attachments.length > 1)
          Text(t.chatPage.fileCount(count: message.attachments.length), style: style),
        if (showState) Text(waitingForMe ? t.chatPage.state.waitingForYou : message.state.label, style: style),
        if (message.errorMessage != null && (message.state == MessageState.failed || message.state == MessageState.partial))
          Text(message.errorMessage!, style: style?.copyWith(color: Theme.of(context).colorScheme.error)),
      ],
    );
  }
}

extension MessageStateLabel on MessageState {
  String get label {
    return switch (this) {
      MessageState.waitingAccept => t.chatPage.state.waitingAccept,
      MessageState.transferring => t.chatPage.state.transferring,
      MessageState.done => t.chatPage.state.done,
      MessageState.partial => t.chatPage.state.partial,
      MessageState.declined => t.chatPage.state.declined,
      MessageState.busy => t.chatPage.state.busy,
      MessageState.canceled => t.chatPage.state.canceled,
      MessageState.failed => t.chatPage.state.failed,
      MessageState.expired => t.chatPage.state.expired,
    };
  }
}
