import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'item_sheets.dart';
import 'location_preview.dart';
import 'pack_store.dart';
import 'pack_models.dart';
import 'pack_style.dart';

class PackAlerts extends StatelessWidget {
  const PackAlerts(this.store, {super.key, required this.go});
  final PackStore store;
  final ValueChanged<int> go;
  Future<void> review(BuildContext c, List<PackItem> warnings) async {
    final i = await packSheet<PackItem>(
      c,
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PackHeading('Review and collect'),
          for (final i in warnings)
            ListTile(
              leading: ItemBadge(i),
              title: Text(i.name),
              subtitle: Text(i.holder ?? i.location),
              onTap: () => Navigator.pop(ctx, i),
            ),
        ],
      ),
    );
    if (i != null && c.mounted) await receiveItem(c, store, i);
  }

  Future<void> leave(BuildContext c, PackItem i) async {
    if (await confirmItem(
      c,
      'Leave ${i.name} behind?',
      i.important
          ? 'This is a high-priority item. Confirm that you intend to leave it behind.'
          : 'This will mark the item as intentionally left for this trip.',
      'Confirm leaving',
    )) {
      store.status(i, PackStatus.left);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = store.trip!;
    final warnings = t.items.where(t.warning).toList();
    final handovers = t.items.where((i) => i.status == PackStatus.handover);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (t.allSet) ...[
          PackBox(
            Column(
              children: [
                const PackBadge(Icons.check_circle, forest, size: 72),
                const PackHeading('All Set!'),
                const AppText(
                  'Your belongings are ready. Have a safe journey!',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            color: tint(emerald),
            border: emerald,
          ),
          const PackHeading('Your packing status'),
          PackBox(
            Column(
              children: [
                for (final status in PackStatus.values)
                  if (t.items.any((i) => i.status == status))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        statusIcon(status),
                        color: statusColor(status),
                      ),
                      title: Text(status.label),
                      trailing: Text(
                        '${t.items.where((i) => i.status == status).length}',
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => go(0),
            child: const AppText('Continue My Journey'),
          ),
          OutlinedButton(
            onPressed: () => go(2),
            child: const AppText('View Trip Map'),
          ),
        ] else ...[
          if (t.mode == TravelMode.out)
            PackBox(
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: PackBadge(Icons.directions_walk, blue),
                title: AppText('Going out?'),
                subtitle: Text(
                  'Items marked At Stay are safe at your accommodation. Enjoy your outing.',
                ),
              ),
              color: tint(blue),
            ),
          if (warnings.isNotEmpty) ...[
            PackBox(
              Column(
                children: [
                  const PackBadge(Icons.notifications_active, red, size: 62),
                  const PackHeading('Attention!'),
                  Text(
                    'You may have left ${warnings.length} ${warnings.length == 1 ? 'item' : 'items'} behind.',
                    textAlign: TextAlign.center,
                  ),
                  if (t.mode == TravelMode.checkout) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Checkout verification · ${t.confirmed} / ${t.items.length} confirmed',
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: t.items.isEmpty ? 0 : t.confirmed / t.items.length,
                      color: forest,
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => review(context, warnings),
                    child: const Text('Review and collect'),
                  ),
                ],
              ),
              color: tint(red),
              border: red.withValues(alpha: .4),
            ),
            for (final i in warnings)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: PackBox(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ItemBadge(i),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              i.name,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (i.important)
                            const Tooltip(
                              message: 'High priority',
                              child: Icon(Icons.priority_high, color: red),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('${i.status.label} · ${i.holder ?? i.location}'),
                      Text('Last recorded · ${stamp(context, i.updated)}'),
                      if (i.point != null)
                        TextButton.icon(
                          onPressed: () => showRecordedLocation(context, i),
                          icon: const Icon(Icons.map_outlined),
                          label: const Text('View recorded location'),
                        ),
                      if (i.point != null)
                        TextButton.icon(
                          onPressed: () => navigateTo(context, i.point),
                          icon: const Icon(Icons.directions),
                          label: const AppText('Navigate to location'),
                        ),
                      Wrap(
                        spacing: 6,
                        children: [
                          FilledButton(
                            onPressed: () => store.status(i, PackStatus.packed),
                            child: const Text('Mark as collected'),
                          ),
                          TextButton(
                            onPressed: () => leave(context, i),
                            child: const Text('Intentionally left behind'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
          if (handovers.isNotEmpty) const PackHeading('Return reminders'),
          for (final i in handovers)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PackBox(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const PackBadge(Icons.schedule, orange),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            t.dueNow(i, DateTime.now())
                                ? 'Collection due now'
                                : 'Return reminder',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Collect your ${i.name} from ${i.holder ?? 'the holder'} ${i.due == null ? 'before checkout' : 'by the expected time'}.',
                    ),
                    Text(stamp(context, i.due ?? t.checkout)),
                    TextButton(
                      onPressed: () => receiveItem(context, store, i),
                      child: const Text('Mark as received'),
                    ),
                  ],
                ),
                color: tint(orange),
              ),
            ),
          if (warnings.isEmpty && handovers.isEmpty)
            PackBox(
              Text(
                t.items.isEmpty
                    ? 'Add items to start checking your belongings.'
                    : 'No active warnings. Review remaining items before checkout.',
              ),
            ),
          if (t.mode != TravelMode.checkout)
            OutlinedButton.icon(
              onPressed: () {
                store.mode(TravelMode.checkout);
              },
              icon: const Icon(Icons.luggage),
              label: const Text('Start checkout review'),
            ),
        ],
      ],
    );
  }
}
