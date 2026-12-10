import 'package:flutter/material.dart';

import '../../core/theme/solo_colors.dart';
import 'pack_models.dart';
import 'pack_style.dart';

/// Read-only counts behind the alert check, shared by the Dashboard and the
/// Alerts tab so both always agree. Uses only the trip's own rules.
class PackAlertCounts {
  PackAlertCounts(PackTrip t, DateTime now)
    : warnings = t.items.where(t.warning).toList(),
      handovers = t.items
          .where((i) => i.status == PackStatus.handover)
          .toList(),
      dueNow = t.items.where((i) => t.dueNow(i, now)).length,
      toConfirm = t.items.where((i) => !i.status.resolved).length,
      allSet = t.allSet,
      empty = t.items.isEmpty;
  final List<PackItem> warnings, handovers;
  final int dueNow, toConfirm;
  final bool allSet, empty;

  /// red = possible left-behind items, orange = returns pending, green = clear.
  Color get tone => warnings.isNotEmpty || dueNow > 0
      ? red
      : handovers.isNotEmpty || toConfirm > 0
      ? orange
      : emerald;

  IconData get icon => warnings.isNotEmpty || dueNow > 0
      ? Icons.notification_important
      : handovers.isNotEmpty || toConfirm > 0
      ? Icons.pending_actions
      : Icons.verified;

  String get headline {
    if (empty) return 'No items yet';
    if (allSet) return 'All belongings confirmed';
    if (warnings.isNotEmpty) {
      return '${warnings.length} ${warnings.length == 1 ? 'item needs' : 'items need'} attention';
    }
    if (dueNow > 0) return 'Collection due now';
    if (handovers.isNotEmpty) {
      return '${handovers.length} ${handovers.length == 1 ? 'item' : 'items'} to collect';
    }
    return 'No active warnings';
  }

  String get detail {
    if (empty) return 'Add items to start checking your belongings.';
    if (allSet) return 'Everything is packed, with you or intentionally left.';
    if (warnings.isNotEmpty) return 'You may be leaving something behind.';
    if (handovers.isNotEmpty) {
      return 'Collect handed-over items before checkout.';
    }
    return '$toConfirm ${toConfirm == 1 ? 'item' : 'items'} still to confirm before checkout.';
  }
}

/// Compact traffic-light summary of the alert check.
class PackAlertSummary extends StatelessWidget {
  const PackAlertSummary(this.counts, {super.key, this.onOpen});
  final PackAlertCounts counts;
  final VoidCallback? onOpen;
  @override
  Widget build(BuildContext context) {
    final c = counts;
    Widget stat(String label, int value, Color color) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: SoloColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: value > 0 ? color.withValues(alpha: .5) : SoloColors.border,
          ),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: value > 0 ? color : SoloColors.textMuted,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
    return PackBox(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onOpen,
            child: Row(
              children: [
                PackBadge(c.icon, c.tone),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.headline,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(c.detail),
                    ],
                  ),
                ),
                if (onOpen != null) const Icon(Icons.chevron_right),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              stat('Left-behind risk', c.warnings.length, red),
              const SizedBox(width: 8),
              stat('To collect', c.handovers.length, orange),
              const SizedBox(width: 8),
              stat('To confirm', c.toConfirm, blue),
            ],
          ),
        ],
      ),
      color: tint(c.tone),
      border: c.tone.withValues(alpha: .35),
    );
  }
}

/// Small section header with a count pill.
class PackSectionLabel extends StatelessWidget {
  const PackSectionLabel(this.text, this.count, this.color, {super.key});
  final String text;
  final int count;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: TextStyle(
            color: ink,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: tint(color),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$count',
            style: TextStyle(fontWeight: FontWeight.w800, color: color),
          ),
        ),
      ],
    ),
  );
}
