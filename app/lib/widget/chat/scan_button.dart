import 'package:flutter/material.dart';
import 'package:localsend_app/config/theme.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/pages/chat/chat_home_state.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/provider/network/scan_facade.dart';
import 'package:localsend_app/widget/rotating_widget.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Searches for nearby devices again. With many network interfaces, the subnet to scan is picked from a menu.
class ScanButton extends StatelessWidget {
  const ScanButton({super.key});

  @override
  Widget build(BuildContext context) {
    final scan = context.ref.watch(chatScanStateProvider);
    final iconColor = scan.scanningWithoutAnimation ? Theme.of(context).colorScheme.warning : null;
    // Only spinning icons are wrapped: a [RotatingWidget] ticks as long as it is mounted.
    final Widget icon = scan.spinning
        ? RotatingWidget(
            duration: const Duration(seconds: 2),
            reverse: true,
            child: Icon(Icons.sync, color: iconColor),
          )
        : Icon(Icons.sync, color: iconColor);

    if (scan.localIps.length <= StartSmartScan.maxInterfaces) {
      return IconButton(
        tooltip: t.sendTab.scan,
        onPressed: () async {
          context.redux(nearbyDevicesProvider).dispatch(ClearFoundDevicesAction());
          await context.global.dispatchAsync(StartSmartScan());
        },
        icon: icon,
      );
    }

    return PopupMenuButton<String>(
      tooltip: t.sendTab.scan,
      onSelected: (ip) async {
        context.redux(nearbyDevicesProvider).dispatch(ClearFoundDevicesAction());
        await context.global.dispatchAsync(StartLegacySubnetScan(subnets: [ip]));
      },
      itemBuilder: (_) => [
        for (final ip in scan.localIps)
          PopupMenuItem(
            value: ip,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _RotatingSyncIcon(ip),
                const SizedBox(width: 10),
                Text(ip),
              ],
            ),
          ),
      ],
      icon: icon,
    );
  }
}

/// A separate widget, so it gets the latest data from provider.
class _RotatingSyncIcon extends StatelessWidget {
  final String ip;

  const _RotatingSyncIcon(this.ip);

  @override
  Widget build(BuildContext context) {
    final scanningIps = context.ref.watch(nearbyDevicesProvider.select((s) => s.runningIps));
    return RotatingWidget(
      duration: const Duration(seconds: 2),
      spinning: scanningIps.contains(ip),
      reverse: true,
      child: const Icon(Icons.sync),
    );
  }
}
