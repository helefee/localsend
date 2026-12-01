import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/config/init.dart';
import 'package:localsend_app/config/theme.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/pages/chat/chat_list_view.dart';
import 'package:localsend_app/pages/chat/chat_share_page.dart';
import 'package:localsend_app/pages/home_page_controller.dart';
import 'package:localsend_app/pages/tabs/chats_tab.dart';
import 'package:localsend_app/pages/tabs/settings_tab.dart';
import 'package:localsend_app/provider/chat/chat_send.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/provider/network/scan_facade.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/util/native/cross_file_converters.dart';
import 'package:localsend_app/util/ui/snackbar.dart';
import 'package:localsend_app/widget/responsive_builder.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// The main navigation: the chats replace the former receive and send tabs.
enum HomeTab {
  chats(Icons.forum),
  settings(Icons.settings)
  ;

  const HomeTab(this.icon);

  final IconData icon;

  String get label {
    switch (this) {
      case HomeTab.chats:
        return t.chatPage.title;
      case HomeTab.settings:
        return t.settingsTab.title;
    }
  }
}

/// Whether files are dragged over the window (desktop).
/// Pages pushed on top of the home page show their own hint, see [ChatThreadPage].
final chatDropHoverProvider = StateProvider<bool>((ref) => false);

/// The device that receives files dropped on the window:
/// the device of the open conversation on the chats tab, if it can be reached.
/// Otherwise the files become the pending selection and "Send to…" asks for the device.
Device? chatDropTarget({required HomeTab currentTab, required ChatState chat, required Map<String, Device> nearby}) {
  final peerKey = chat.openPeerKey;
  if (currentTab != HomeTab.chats || peerKey == null) {
    return null;
  }
  return findChatDevice(nearby, peerKey) ?? chat.openDevice;
}

class HomePage extends StatefulWidget {
  final HomeTab initialTab;

  /// It is important for the initializing step
  /// because the first init clears the cache
  final bool appStart;

  const HomePage({
    required this.initialTab,
    required this.appStart,
    super.key,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with Refena {
  bool _dragAndDropIndicator = false;

  @override
  void initState() {
    super.initState();

    ensureRef((ref) async {
      ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(widget.initialTab));
      await postInit(context, ref, widget.appStart);
      // Formerly done when the send tab was opened: the nearby devices are part of the chat list now.
      if (ref.read(nearbyDevicesProvider).devices.isEmpty) {
        await ref.global.dispatchAsync(StartSmartScan());
      }
    });
  }

  void _setDragging(bool dragging) {
    setState(() => _dragAndDropIndicator = dragging);
    ref.notifier(chatDropHoverProvider).setState((_) => dragging);
  }

  String _dropLabel(HomeTab currentTab) {
    final chat = ref.read(conversationProvider);
    final device = chatDropTarget(currentTab: currentTab, chat: chat, nearby: ref.read(chatNearbyDevicesProvider));
    if (device == null) {
      return t.chatPage.dropToChoose;
    }
    return t.chatPage.dropToSend(alias: chat.conversations[chat.openPeerKey]?.alias ?? device.alias);
  }

  @override
  Widget build(BuildContext context) {
    Translations.of(context); // rebuild on locale change
    final vm = context.watch(homePageControllerProvider);
    final unreadCount = context.watch(conversationProvider.select((s) => s.conversations.values.fold(0, (sum, c) => sum + c.unreadCount)));

    return DropTarget(
      onDragEntered: (_) => _setDragging(true),
      onDragExited: (_) => _setDragging(false),
      onDragDone: (event) async {
        _setDragging(false);
        // the drop may contain a mix of files and directories
        final droppedDirectories = event.files.where((file) => Directory(file.path).existsSync()).toList();
        final droppedFiles = event.files.where((file) => !Directory(file.path).existsSync()).toList();

        // An open conversation receives the dropped items directly.
        // The drop target covers the whole window, also pages pushed on top (e.g. a conversation on a narrow window).
        final chatDevice = chatDropTarget(
          currentTab: vm.currentTab,
          chat: ref.read(conversationProvider),
          nearby: ref.read(chatNearbyDevicesProvider),
        );
        if (chatDevice != null) {
          final files = [
            for (final directory in droppedDirectories) ...await readDirectoryAsCrossFiles(directory.path),
            for (final file in droppedFiles) await CrossFileConverters.convertXFile(file),
          ];
          await sendFilesFromChat(ref, chatDevice, files);
          return;
        }
        if (vm.currentTab == HomeTab.chats && ref.read(conversationProvider).openPeerKey != null) {
          // A conversation is open, but its device cannot be reached.
          if (context.mounted) {
            context.showSnackBar(t.chatPage.offline);
          }
          return;
        }

        for (final directory in droppedDirectories) {
          await ref.redux(selectedSendingFilesProvider).dispatchAsync(AddDirectoryAction(directory.path));
        }

        if (droppedFiles.isNotEmpty) {
          await ref
              .redux(selectedSendingFilesProvider)
              .dispatchAsync(
                AddFilesAction(
                  files: droppedFiles,
                  converter: CrossFileConverters.convertXFile,
                ),
              );
        }
        // No conversation open: ask for the device. Backing out keeps the items pending.
        await showSendTargets(ref);
      },
      child: ResponsiveBuilder(
        builder: (sizingInformation) {
          return Scaffold(
            body: Row(
              children: [
                if (!sizingInformation.isMobile)
                  NavigationRail(
                    selectedIndex: vm.currentTab.index,
                    onDestinationSelected: (index) => vm.changeTab(HomeTab.values[index]),
                    extended: sizingInformation.isDesktop,
                    backgroundColor: Theme.of(context).cardColorWithElevation,
                    leading: sizingInformation.isDesktop
                        ? const Column(
                            children: [
                              SizedBox(height: 20),
                              Text(
                                'LocalSend',
                                style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center,
                              ),
                              SizedBox(height: 20),
                            ],
                          )
                        : null,
                    destinations: HomeTab.values.map((tab) {
                      return NavigationRailDestination(
                        icon: _TabIcon(tab: tab, unreadCount: unreadCount),
                        label: Text(tab.label),
                      );
                    }).toList(),
                  ),
                Expanded(
                  child: SafeArea(
                    left: sizingInformation.isMobile,
                    child: Stack(
                      children: [
                        PageView(
                          controller: vm.controller,
                          physics: const NeverScrollableScrollPhysics(),
                          children: const [
                            ChatsTab(),
                            SettingsTab(),
                          ],
                        ),
                        if (_dragAndDropIndicator)
                          Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: Theme.of(context).scaffoldBackgroundColor,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.file_download, size: 128),
                                const SizedBox(height: 30),
                                Text(
                                  _dropLabel(vm.currentTab),
                                  style: Theme.of(context).textTheme.titleLarge,
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            bottomNavigationBar: sizingInformation.isMobile
                ? NavigationBar(
                    selectedIndex: vm.currentTab.index,
                    onDestinationSelected: (index) => vm.changeTab(HomeTab.values[index]),
                    destinations: HomeTab.values.map((tab) {
                      return NavigationDestination(
                        icon: _TabIcon(tab: tab, unreadCount: unreadCount),
                        label: tab.label,
                      );
                    }).toList(),
                  )
                : null,
          );
        },
      ),
    );
  }
}

/// The tab icon, with the number of unread messages on the chats tab.
class _TabIcon extends StatelessWidget {
  final HomeTab tab;
  final int unreadCount;

  const _TabIcon({required this.tab, required this.unreadCount});

  @override
  Widget build(BuildContext context) {
    if (tab != HomeTab.chats || unreadCount == 0) {
      return Icon(tab.icon);
    }
    return Badge(
      label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
      child: Icon(tab.icon),
    );
  }
}
