import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/pages/chat/chat_home_state.dart';
import 'package:localsend_app/pages/chat/chat_list_view.dart';
import 'package:localsend_app/pages/chat/chat_share_page.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

CrossFile _file(String name) => CrossFile(
  name: name,
  fileType: FileType.image,
  size: 1024,
  thumbnail: null,
  asset: null,
  path: '/pictures/$name',
  bytes: null,
  lastModified: null,
  lastAccessed: null,
);

const _scan = ChatScanState(spinning: false, scanningWithoutAnimation: false, localIps: []);

/// Opens the page on top of a home page, like [showSendTargets].
Future<RefenaContainer> _pump(WidgetTester tester, List<CrossFile> files, Map<String, Device> nearby) async {
  final container = RefenaContainer(
    overrides: [
      chatNearbyDevicesProvider.overrideWithBuilder((ref) => nearby),
      chatScanStateProvider.overrideWithBuilder((ref) => _scan),
    ],
  );
  container.redux(selectedSendingFilesProvider).dispatch(AddCrossFilesAction(files));
  await tester.pumpWidget(
    RefenaScope.withContainer(
      container: container,
      child: MaterialApp(
        navigatorKey: Routerino.navigatorKey,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => await context.push(() => const ChatSharePage()),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await _settle(tester);
  return container;
}

/// The spinner of "searching" never settles.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() => LocaleSettings.setLocale(AppLocale.en));

  testWidgets('shows the pending items and the nearby devices', (tester) async {
    await _pump(
      tester,
      [createMessageCrossFile('Look at this'), _file('a.jpg'), _file('b.jpg')],
      {'peer': Device.empty.copyWith(fingerprint: 'peer', alias: 'Nice Banana')},
    );
    expect(find.text(t.chatPage.share.title), findsOneWidget);
    expect(find.text('Look at this'), findsOneWidget);
    expect(find.text(t.chatPage.fileCount(count: 2)), findsOneWidget);
    expect(find.text('Nice Banana'), findsOneWidget);
    expect(find.text(t.chatPage.share.searching), findsNothing);
    // The former send tab: manual address, favorites and share via link.
    expect(find.text(t.sendTab.manualSending), findsOneWidget);
    expect(find.text(t.dialogs.favoriteDialog.title), findsOneWidget);
    expect(find.text(t.sendTab.sendModes.link), findsOneWidget);
    expect(ChatSharePage.isOpen, isTrue);
  });

  testWidgets('waits for devices when none is nearby', (tester) async {
    await _pump(tester, [_file('a.jpg')], const {});
    expect(find.text('a.jpg'), findsOneWidget);
    expect(find.text(t.chatPage.share.searching), findsOneWidget);
  });

  testWidgets('backing out keeps the items pending', (tester) async {
    final file = _file('a.jpg');
    final container = await _pump(tester, [file], const {});
    await tester.pageBack();
    await _settle(tester);
    expect(find.byType(ChatSharePage), findsNothing);
    expect(ChatSharePage.isOpen, isFalse);
    expect(container.read(selectedSendingFilesProvider), [file]);
  });

  testWidgets('without pending items, it asks to add some and devices cannot be picked', (tester) async {
    await _pump(tester, const [], {'peer': Device.empty.copyWith(fingerprint: 'peer', alias: 'Nice Banana')});
    expect(find.text(t.chatPage.share.nothing), findsOneWidget);
    expect(find.byKey(const ValueKey('share-attach')), findsOneWidget);
    final tile = tester.widget<ListTile>(find.ancestor(of: find.text('Nice Banana'), matching: find.byType(ListTile)));
    expect(tile.enabled, isFalse);
  });

  testWidgets('several devices can be checked (former multiple recipients)', (tester) async {
    await _pump(
      tester,
      [_file('a.jpg')],
      {
        'a': Device.empty.copyWith(fingerprint: 'a', ip: '192.168.1.2', alias: 'Nice Banana'),
        'b': Device.empty.copyWith(fingerprint: 'b', ip: '192.168.1.3', alias: 'Brave Kiwi'),
      },
    );
    await tester.tap(find.byKey(const ValueKey('share-multiple')));
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsNWidgets(2));
    expect(find.text(t.chatPage.share.sendToCount(count: 0)), findsOneWidget);

    await tester.tap(find.text('Nice Banana'));
    await tester.tap(find.text('Brave Kiwi'));
    await tester.pumpAndSettle();
    expect(find.text(t.chatPage.share.sendToCount(count: 2)), findsOneWidget);
  });
}
