import 'package:dart_ping/dart_ping.dart';
import 'package:material_ui/material_ui.dart' hide ConnectionState;
import 'package:pingadinga/hiccup.dart';
import 'package:pingadinga/models/list_item_model.dart';
import 'package:pingadinga/network_item.dart';
import 'package:pingadinga/network_state_chip.dart';
import 'package:pingadinga/response_time.dart';

import 'latest_hiccup_timestamp.dart';

class MiniNetworkItem extends StatelessWidget {
  final DeviceModel device;
  final PingEvent? latestPing;
  final ConnectionState connectionState;
  final bool isPaused;
  final Hiccup? latestHiccup;

  const MiniNetworkItem({
    super.key,
    required this.device,
    required this.latestPing,
    required this.connectionState,
    required this.latestHiccup,
    required this.isPaused,
  });

  @override
  Widget build(BuildContext context) {
    return Card.filled(
      clipBehavior: Clip.hardEdge,
      color:
          latestHiccup != null
              ? Colors.deepOrange.shade900
              : isPaused
              ? Colors.blue.shade900
              : connectionState == ConnectionState.disconnected
              ? const Color.fromARGB(255, 110, 21, 21)
              : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadiusGeometry.all(Radius.circular(4)),
      ),
      child: SizedBox(
        width: 100,
        height: 100,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(2.0),
                child: Text(
                  device.name,
                  style: Theme.of(context).textTheme.labelLarge,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 8,
                ),
              ),
            ),
            Container(
              color: Colors.grey.shade900,
              padding: const EdgeInsets.all(2.0),
              child: Row(
                children: [
                  latestHiccup != null
                      ? LatestHiccup(
                        hiccup: latestHiccup!,
                        variance: Variance.xSmall,
                      )
                      : ConnectionStateChip(connectionState: connectionState),
                  const Spacer(),

                  ResponseTime(
                    fontSize: 14,
                    milliseconds: switch (latestPing) {
                      PingResponse p => p.time?.inMilliseconds,
                      _ => null,
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
