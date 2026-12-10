import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'item_sheets.dart';
import 'location_preview.dart';
import 'pack_store.dart';
import 'pack_models.dart';
import 'pack_overview.dart';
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

  Widget warningCard(BuildContext context, PackItem i) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: PackBox(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ItemBadge(i),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      i.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${i.status.label} · ${i.holder ?? i.location}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (i.important)
                const Tooltip(
                  message: 'High priority',
                  child: Icon(Icons.priority_high, color: red),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text('Last recorded · ${stamp(context, i.updated)}'),
          if (i.point != null)
            Wrap(
              children: [
                TextButton.icon(
                  onPressed: () => showRecordedLocation(context, i),
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('View recorded location'),
                ),
                TextButton.icon(
                  onPressed: () => navigateTo(context, i.point),
                  icon: const Icon(Icons.directions),
                  label: const AppText('Navigate to location'),
                ),
              ],
            ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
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
      border: red.withValues(alpha: .35),
    ),
  );

  Widget handoverCard(BuildContext context, PackTrip t, PackItem i) {
    final due = t.dueNow(i, DateTime.now());
    final color = due ? red : orange;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PackBox(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                PackBadge(due ? Icons.alarm : Icons.schedule, color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    due ? 'Collection due now' : 'Return reminder',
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
            Text(
              stamp(context, i.due ?? t.checkout),
              style: TextStyle(fontWeight: FontWeight.w700, color: color),
            ),
            const SizedBox(height: 4),
            FilledButton.tonal(
              onPressed: () => receiveItem(context, store, i),
              child: const Text('Mark as received'),
            ),
          ],
        ),
        color: tint(color),
        border: color.withValues(alpha: .35),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = store.trip!;
    final now = DateTime.now();
    final counts = PackAlertCounts(t, now);
    final warnings = counts.warnings;
    // Due-now collections first; otherwise keep the list order.
    final handovers = [
      ...counts.handovers.where((i) => t.dueNow(i, now)),
      ...counts.handovers.where((i) => !t.dueNow(i, now)),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (t.allSet) ...[
          PackBox(
            Column(
              children: [
                PackBadge(Icons.check_circle, forest, size: 72),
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
          PackAlertSummary(counts),
          if (t.mode == TravelMode.out)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: PackBox(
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
            ),
          if (warnings.isNotEmpty) ...[
            const SizedBox(height: 12),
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
            PackSectionLabel('Needs attention', warnings.length, red),
            for (final i in warnings) warningCard(context, i),
          ],
          if (handovers.isNotEmpty) ...[
            PackSectionLabel('Return reminders', handovers.length, orange),
            for (final i in handovers) handoverCard(context, t, i),
          ],
          if (t.mode != TravelMode.checkout) ...[
            const SizedBox(height: 12),
            PackBox(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Leaving your stay?',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const Text(
                    'Run a checkout review to confirm every item before you go.',
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      store.mode(TravelMode.checkout);
                    },
                    icon: const Icon(Icons.luggage),
                    label: const Text('Start checkout review'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}
