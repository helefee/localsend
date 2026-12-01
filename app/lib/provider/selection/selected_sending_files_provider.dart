import 'dart:convert' show jsonDecode, utf8;
import 'dart:io';
import 'dart:typed_data';

import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/util/native/cache_helper.dart';
import 'package:localsend_app/util/native/channel/android_channel.dart' as android_channel;
import 'package:localsend_app/util/native/cross_file_converters.dart';
import 'package:localsend_app/util/send_ignore.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:localsend_isolates/rust/api/metadata.dart';
import 'package:localsend_isolates/util/content_uri_helper.dart';
import 'package:localsend_isolates/util/file_path_helper.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:refena_flutter/refena_flutter.dart';
import 'package:share_handler/share_handler.dart';
import 'package:uuid/uuid.dart';

final _logger = Logger('SelectedSendingFiles');
const _uuid = Uuid();

/// Manages files selected for sending.
/// Will stay alive even after a session has been completed to send the same files to another device.
final selectedSendingFilesProvider = ReduxProvider<SelectedSendingFilesNotifier, List<CrossFile>>((ref) {
  return SelectedSendingFilesNotifier();
});

class SelectedSendingFilesNotifier extends ReduxNotifier<List<CrossFile>> {
  @override
  List<CrossFile> init() => [];
}

/// Adds a message.
/// Creates the in-memory text file of a "message request".
CrossFile createMessageCrossFile(String message) {
  final List<int> bytes = utf8.encode(message);
  return CrossFile(
    name: '${_uuid.v4()}.txt',
    fileType: FileType.text,
    size: bytes.length,
    thumbnail: null,
    asset: null,
    path: null,
    bytes: bytes,
    lastModified: null,
    lastAccessed: null,
  );
}

class AddMessageAction extends ReduxAction<SelectedSendingFilesNotifier, List<CrossFile>> {
  final String message;
  final int? index;

  AddMessageAction({
    required this.message,
    this.index,
  });

  @override
  List<CrossFile> reduce() {
    final file = createMessageCrossFile(message);

    return List.unmodifiable(
      [
        ...state,
      ]..insert(index ?? state.length, file),
    );
  }
}

/// Updates a message.
class UpdateMessageAction extends ReduxAction<SelectedSendingFilesNotifier, List<CrossFile>> {
  final String message;
  final int index;

  UpdateMessageAction({
    required this.message,
    required this.index,
  });

  @override
  List<CrossFile> reduce() {
    dispatch(RemoveSelectedFileAction(index));
    dispatch(AddMessageAction(message: message, index: index));
    return state;
  }
}

/// Adds a binary file to the list.
/// During the sending process, the file will be read from the memory.
class AddBinaryAction extends ReduxAction<SelectedSendingFilesNotifier, List<CrossFile>> {
  final Uint8List bytes;
  final FileType fileType;
  final String fileName;

  AddBinaryAction({
    required this.bytes,
    required this.fileType,
    required this.fileName,
  });

  @override
  List<CrossFile> reduce() {
    final file = CrossFile(
      name: fileName,
      fileType: fileType,
      size: bytes.length,
      thumbnail: fileType == FileType.image ? bytes : null,
      asset: null,
      path: null,
      bytes: bytes,
      lastModified: null,
      lastAccessed: null,
    );

    return List.unmodifiable([
      ...state,
      file,
    ]);
  }
}

/// Adds one or more files to the list.
class AddFilesAction<T> extends AsyncReduxAction<SelectedSendingFilesNotifier, List<CrossFile>> {
  final Iterable<T> files;
  final Future<CrossFile> Function(T) converter;

  AddFilesAction({
    required this.files,
    required this.converter,
  });

  @override
  Future<List<CrossFile>> reduce() async {
    final newFiles = <CrossFile>[];
    for (final file in files) {
      // we do it sequential because there are bugs
      //  https://github.com/fluttercandies/flutter_photo_manager/issues/589

      final crossFile = await converter(file);
      final isAlreadySelect = state.any((element) => element.isSameFile(otherFile: crossFile));
      if (!isAlreadySelect) {
        newFiles.add(crossFile);
      }
    }
    return List.unmodifiable([
      ...state,
      ...newFiles,
    ]);
  }
}

/// Reads the files inside [directoryPath] recursively, respecting `.localsendignore` files.
/// The file names are relative to the parent of the directory (`folder/sub/file.txt`).
Future<List<CrossFile>> readDirectoryAsCrossFiles(String directoryPath) async {
  _logger.info('Reading files in $directoryPath');
  final newFiles = <CrossFile>[];
  final directoryName = p.basename(directoryPath);
  final sendIgnore = SendIgnore();
  await for (final entity in Directory(directoryPath).list(recursive: true)) {
    if (entity is File) {
      final innerRelative = p.relative(entity.path, from: directoryPath).replaceAll('\\', '/');
      final relative = '$directoryName/$innerRelative';
      if (sendIgnore.isIgnoreFile(p.basename(entity.path))) {
        sendIgnore.loadIgnoreContent(
          parentPath: innerRelative.contains('/') ? p.dirname(innerRelative) : null,
          ignoreContents: await entity.readAsLines(),
        );
        _logger.info('Loaded ignore file: $innerRelative');
        continue;
      } else if (sendIgnore.isIgnored(innerRelative)) {
        _logger.info('Ignored: $innerRelative');
        continue;
      }

      _logger.info('Add file $relative');

      final metadata = await readFileMetadata(path: entity.path);
      final file = CrossFile(
        name: relative,
        fileType: relative.guessFileType(),
        size: entity.lengthSync(),
        thumbnail: null,
        asset: null,
        path: entity.path,
        bytes: null,
        lastModified: metadata?.modified,
        lastAccessed: metadata?.accessed,
      );

      newFiles.add(file);
    }
  }
  return newFiles;
}

/// Adds files inside the directory recursively.
class AddDirectoryAction extends AsyncReduxAction<SelectedSendingFilesNotifier, List<CrossFile>> {
  final String directoryPath;

  AddDirectoryAction(this.directoryPath);

  @override
  Future<List<CrossFile>> reduce() async {
    final newFiles = <CrossFile>[];
    for (final file in await readDirectoryAsCrossFiles(directoryPath)) {
      final isAlreadySelect = state.any((element) => element.isSameFile(otherFile: file));
      if (!isAlreadySelect) {
        newFiles.add(file);
      }
    }

    return List.unmodifiable([
      ...state,
      ...newFiles,
    ]);
  }
}

/// A special [AddDirectoryAction] specifically for Android.
class AddAndroidDirectoryAction extends AsyncReduxAction<SelectedSendingFilesNotifier, List<CrossFile>> {
  final android_channel.PickDirectoryResult result;

  AddAndroidDirectoryAction(this.result);

  @override
  Future<List<CrossFile>> reduce() async {
    final newFiles = <CrossFile>[];
    _logger.info('Reading files in ${result.directoryUri}');

    final basePath = ContentUriHelper.getPathFromTreeUri(result.directoryUri);
    if (basePath == null) {
      _logger.warning('Could not get base path from ${result.directoryUri}');
      return state;
    }
    final folderName = ContentUriHelper.getEntityNameFromPath(basePath);
    if (folderName == null) {
      _logger.warning('Could not get folder name from $basePath');
      return state;
    }

    for (final file in result.files) {
      final relative = ContentUriHelper.guessRelativePathFromPickedFileContentUri(
        folderContentUri: result.directoryUri,
        basePath: basePath,
        folderName: folderName,
        uri: file.uri,
      );
      if (relative == null) {
        _logger.warning('Could not get relative path from ${file.uri}');
        continue;
      }
      _logger.info('Add file $relative (${file.uri})');

      final crossFile = CrossFile(
        name: relative,
        fileType: file.name.guessFileType(),
        size: file.size,
        thumbnail: null,
        asset: null,
        path: file.uri,
        bytes: null,
        // SAF only provides milliseconds, so there is no point statting in Rust.
        lastModified: file.lastModified,
        lastAccessed: null,
      );

      final isAlreadySelect = state.any((element) => element.isSameFile(otherFile: crossFile));
      if (!isAlreadySelect) {
        newFiles.add(crossFile);
      }
    }

    return List.unmodifiable([
      ...state,
      ...newFiles,
    ]);
  }
}

/// Removes a file at the given [index].
class RemoveSelectedFileAction extends ReduxAction<SelectedSendingFilesNotifier, List<CrossFile>> with GlobalActions {
  final int index;

  RemoveSelectedFileAction(this.index);

  @override
  List<CrossFile> reduce() {
    return List<CrossFile>.unmodifiable([...state]..removeAt(index));
  }

  @override
  void after() {
    if (state.isEmpty) {
      global.dispatchAsync(ClearCacheAction()); // ignore: discarded_futures
    }
  }
}

/// Loads the selection from the arguments of the app start.
/// Returns `true` if files were added.
/// Adds already converted files, e.g. from [crossFilesFromArgs].
/// Messages (no path) are always added, files only if they are not selected yet.
class AddCrossFilesAction extends ReduxAction<SelectedSendingFilesNotifier, List<CrossFile>> {
  final List<CrossFile> files;

  AddCrossFilesAction(this.files);

  @override
  List<CrossFile> reduce() {
    final newFiles = <CrossFile>[];
    for (final file in files) {
      final isAlreadySelect = file.path != null && [...state, ...newFiles].any((element) => element.isSameFile(otherFile: file));
      if (!isAlreadySelect) {
        newFiles.add(file);
      }
    }
    return List.unmodifiable([...state, ...newFiles]);
  }
}

/// Reads the files, directories (`folder/sub/file.txt`), messages (`--text`) and share payloads (`--share`)
/// passed as command line arguments.
Future<List<CrossFile>> crossFilesFromArgs(List<String> args) async {
  final result = <CrossFile>[];
  bool nextShare = false;
  bool nextText = false;
  for (final arg in args) {
    if (arg == '--share') {
      nextShare = true;
      continue;
    }
    if (arg == '--text' || arg == '-t') {
      nextText = true;
      continue;
    }
    if (nextShare) {
      nextShare = false;
      final json = jsonDecode(arg);
      result.addAll(await crossFilesFromSharedMedia(SharedMedia.decode(json)));
      continue;
    }
    if (nextText) {
      nextText = false;
      if (arg.trim().isNotEmpty) {
        result.add(createMessageCrossFile(arg.trim()));
      }
      continue;
    }
    if (arg.startsWith('-')) {
      continue;
    }

    final file = File(arg);
    final directory = Directory(arg);

    if (file.existsSync()) {
      result.add(await CrossFileConverters.convertFile(file));
    } else if (directory.existsSync()) {
      result.addAll(await readDirectoryAsCrossFiles(arg));
    }
  }
  return result;
}

/// The message and the files shared by another app.
Future<List<CrossFile>> crossFilesFromSharedMedia(SharedMedia payload) async {
  final message = payload.content;
  return [
    if (message != null && message.trim().isNotEmpty) createMessageCrossFile(message),
    for (final attachment in payload.attachments?.nonNulls ?? <SharedAttachment>[]) await CrossFileConverters.convertSharedAttachment(attachment),
  ];
}

/// Removes all files from the list.
class ClearSelectionAction extends ReduxAction<SelectedSendingFilesNotifier, List<CrossFile>> with GlobalActions {
  @override
  List<CrossFile> reduce() {
    return const [];
  }

  @override
  void after() {
    global.dispatchAsync(ClearCacheAction()); // ignore: discarded_futures
  }
}

/// Replaces the selection without clearing the cache, unlike [ClearSelectionAction]:
/// the files may still be sent (e.g. the pending selection has just been handed to a chat).
class SetSelectionAction extends ReduxAction<SelectedSendingFilesNotifier, List<CrossFile>> {
  final List<CrossFile> files;

  SetSelectionAction(this.files);

  @override
  List<CrossFile> reduce() => List.unmodifiable(files);
}
