import 'dart:io';

import 'package:localsend_app/util/shared_preferences/shared_preferences_portable.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart' as path_provider;

/// The directory of the chat history.
/// In portable mode, it is located next to the portable settings file.
Future<Directory> getChatDirectory({required bool portable}) async {
  if (portable) {
    return Directory(p.join(File(portableSettingsPath()).parent.path, 'chats'));
  }
  final support = await path_provider.getApplicationSupportDirectory();
  return Directory(p.join(support.path, 'chats'));
}
