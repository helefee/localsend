import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/pages/chat/chat_home_state.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';

void main() {
  group('takePendingSelection', () {
    test('returns the pending items and empties the selection', () {
      final ref = RefenaContainer();
      final text = createMessageCrossFile('hello');
      ref.redux(selectedSendingFilesProvider).dispatch(AddCrossFilesAction([text]));

      expect(takePendingSelection(ref), [text]);
      expect(ref.read(selectedSendingFilesProvider), isEmpty);
    });

    test('returns nothing when nothing is pending', () {
      final ref = RefenaContainer();
      expect(takePendingSelection(ref), isEmpty);
    });
  });

  group('collectPicked', () {
    test('returns only the picked items and keeps the pending selection', () async {
      final ref = RefenaContainer();
      final pending = createMessageCrossFile('pending');
      final picked = createMessageCrossFile('picked');
      ref.redux(selectedSendingFilesProvider).dispatch(AddCrossFilesAction([pending]));

      final result = await collectPicked(ref, () async {
        ref.redux(selectedSendingFilesProvider).dispatch(AddCrossFilesAction([picked]));
      });

      expect(result, [picked]);
      expect(ref.read(selectedSendingFilesProvider), [pending]);
    });

    test('restores the pending selection when picking fails', () async {
      final ref = RefenaContainer();
      final pending = createMessageCrossFile('pending');
      ref.redux(selectedSendingFilesProvider).dispatch(AddCrossFilesAction([pending]));

      await expectLater(collectPicked(ref, () async => throw Exception('canceled')), throwsException);
      expect(ref.read(selectedSendingFilesProvider), [pending]);
    });

    test('returns nothing when the picker is canceled', () async {
      final ref = RefenaContainer();
      expect(await collectPicked(ref, () async {}), isEmpty);
    });
  });
}
