import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/provider/animation_provider.dart';
import 'package:localsend_app/provider/device_info_provider.dart';
import 'package:localsend_app/provider/local_ip_provider.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/provider/network/server/server_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// This device, as shown in the header of the chat list (formerly the receive tab).
class ChatIdentity {
  final String alias;
  final DeviceType deviceType;

  /// Whether the server runs, i.e. other devices can send to this device.
  final bool receiving;
  final int? port;
  final List<String> localIps;
  final bool quickSave;
  final bool quickSaveFromFavorites;

  const ChatIdentity({
    required this.alias,
    required this.deviceType,
    required this.receiving,
    required this.port,
    required this.localIps,
    required this.quickSave,
    required this.quickSaveFromFavorites,
  });
}

/// Separate provider so the chat UI can be tested without the server and the settings.
final chatIdentityProvider = ViewProvider<ChatIdentity>((ref) {
  final settings = ref.watch(settingsProvider);
  final server = ref.watch(serverProvider);
  return ChatIdentity(
    alias: server?.alias ?? settings.alias,
    deviceType: ref.watch(deviceInfoProvider.select((s) => s.deviceType)),
    receiving: server != null,
    port: server?.port,
    localIps: ref.watch(localIpProvider.select((s) => s.localIps)),
    quickSave: settings.quickSave,
    quickSaveFromFavorites: settings.quickSaveFromFavorites,
  );
});

/// The state of the device scan (formerly on the send tab).
class ChatScanState {
  /// Whether a scan runs and should be animated.
  final bool spinning;

  /// Whether a legacy subnet scan runs while animations are disabled.
  final bool scanningWithoutAnimation;

  /// The local IPs, one subnet scan per IP.
  final List<String> localIps;

  const ChatScanState({required this.spinning, required this.scanningWithoutAnimation, required this.localIps});
}

/// Separate provider so the chat UI can be tested without the discovery.
final chatScanStateProvider = ViewProvider<ChatScanState>((ref) {
  final (scanningFavorites, scanningIps) = ref.watch(nearbyDevicesProvider.select((s) => (s.runningFavoriteScan, s.runningIps)));
  final animations = ref.watch(animationProvider);
  return ChatScanState(
    spinning: (scanningFavorites || scanningIps.isNotEmpty) && animations,
    scanningWithoutAnimation: !animations && scanningIps.isNotEmpty,
    localIps: ref.watch(localIpProvider.select((s) => s.localIps)),
  );
});

/// Takes the pending selection (shared items, pasted or dropped files, picked in "Send to…")
/// out of [selectedSendingFilesProvider], so it can be sent from a chat.
/// The cache is not cleared: the files are still needed for sending.
List<CrossFile> takePendingSelection(Ref ref) {
  final files = ref.read(selectedSendingFilesProvider);
  if (files.isNotEmpty) {
    ref.redux(selectedSendingFilesProvider).dispatch(SetSelectionAction(const []));
  }
  return files;
}

/// Runs [pick] (e.g. a [PickFileAction], which adds to [selectedSendingFilesProvider])
/// and returns only the picked items. The pending selection is left as it was.
Future<List<CrossFile>> collectPicked(Ref ref, Future<void> Function() pick) async {
  final selection = ref.redux(selectedSendingFilesProvider);
  final pending = ref.read(selectedSendingFilesProvider);
  selection.dispatch(SetSelectionAction(const []));
  try {
    await pick();
    return ref.read(selectedSendingFilesProvider);
  } finally {
    selection.dispatch(SetSelectionAction(pending));
  }
}

/// The total size of [files], text messages included.
int totalSizeOf(List<CrossFile> files) => files.fold(0, (sum, f) => sum + f.size);
