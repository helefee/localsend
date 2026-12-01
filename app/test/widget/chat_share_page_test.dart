import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/pages/chat/chat_list_view.dart';
import 'package:localsend_app/pages/chat/chat_share_page.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:refena_flutter/refena_flutter.dart';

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

Future<void> _pump(WidgetTester tester, List<CrossFile> files, Map<String, Device> nearby) async {
  await tester.pumpWidget(
    RefenaScope(
      overrides: [chatNearbyDevicesProvider.overrideWithBuilder((ref) => nearby)],
      child: MaterialApp(home: ChatSharePage(files: files)),
    ),
  );
  await tester.pump();
}

void main() {
  setUp(() => LocaleSettings.setLocale(AppLocale.en));

  testWidgets('shows the shared content and the nearby devices', (tester) async {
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
    expect(find.text(t.chatPage.share.openSendTab), findsOneWidget);
  });

  testWidgets('waits for devices when none is nearby', (tester) async {
    await _pump(tester, [_file('a.jpg')], const {});
    expect(find.text('a.jpg'), findsOneWidget);
    expect(find.text(t.chatPage.share.searching), findsOneWidget);
  });
}
