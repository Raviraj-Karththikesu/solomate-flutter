import '../../core/theme/solo_colors.dart';

import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'pack_models.dart';
import 'pack_overview.dart';
import 'pack_store.dart';
import 'pack_style.dart';

class PackFeatureCard extends StatelessWidget {
  const PackFeatureCard({super.key, required this.onOpen});
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      boxShadow: const [
        BoxShadow(
          blurRadius: 14,
          offset: Offset(0, 5),
          color: Color(0x22064e3b),
        ),
      ],
    ),
    child: Stack(
      children: [
        Positioned.fill(child: Image.asset(heroImage, fit: BoxFit.cover)),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xfb064e3b),
                  Color(0xd0007055),
                  Color(0x88103d31),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.backpack_outlined, color: gold, size: 32),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: gold,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'NEW',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: forest,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const AppText(
                'Pack Checker',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 28,
                ),
              ),
              const Text(
                'Never Leave Your Belongings Behind.',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Track, pack, and protect your travel essentials.',
                style: TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.arrow_forward),
                label: const AppText('Explore Pack Checker'),
                style: FilledButton.styleFrom(
                  backgroundColor: gold,
                  foregroundColor: forest,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class PackDashboard extends StatelessWidget {
  const PackDashboard({
    super.key,
    required this.store,
    required this.go,
    required this.add,
  });
  final PackStore store;
  final ValueChanged<int> go;
  final ValueChanged<bool> add;
  @override
  Widget build(BuildContext context) {
    final t = store.trip!;
    final ratio = t.items.isEmpty ? 0.0 : t.ready / t.items.length;
    final counts = PackAlertCounts(t, DateTime.now());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              Positioned.fill(child: Image.asset(heroImage, fit: BoxFit.cover)),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x33052e23), Color(0xf505392c)],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 36, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sample trip',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Text(
                      'Ella Adventure',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        const Text(
                          'Ella, Sri Lanka',
                          style: TextStyle(color: Colors.white),
                        ),
                        Text(
                          '${shortDate(context, t.start)} – ${shortDate(context, t.checkout)}',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const PackHeading('Packing progress'),
        PackBox(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox.square(
                    dimension: 78,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(end: ratio),
                            duration: const Duration(milliseconds: 320),
                            builder: (_, v, _) => CircularProgressIndicator(
                              value: v,
                              strokeWidth: 8,
                              color: emerald,
                              backgroundColor: tint(emerald),
                              strokeCap: StrokeCap.round,
                            ),
                          ),
                        ),
                        Text(
                          '${(ratio * 100).round()}%',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: SoloColors.isDark ? emerald : forest,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${t.ready} / ${t.items.length}',
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            height: 1.15,
                          ),
                        ),
                        const AppText('Items ready'),
                        AppText(
                          'Packed or with you',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (t.items.isNotEmpty) ...[
                const Divider(height: 24),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in PackStatus.values)
                      if (t.items.any((i) => i.status == s))
                        _StatusCount(
                          s,
                          t.items.where((i) => i.status == s).length,
                          onTap: () => go(1),
                        ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => add(false),
                icon: const Icon(Icons.add),
                label: const AppText('Add Item'),
                style: FilledButton.styleFrom(
                  backgroundColor: gold,
                  foregroundColor: forest,
                  minimumSize: const Size.fromHeight(50),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => add(true),
                icon: const Icon(Icons.auto_awesome, color: orange),
                label: const Text('Common Items'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
              ),
            ),
          ],
        ),
        const PackHeading('Alert check'),
        PackAlertSummary(counts, onOpen: () => go(3)),
        const PackHeading('Travel mode'),
        PackBox(
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: PackBadge(
              [Icons.bed, Icons.directions_walk, Icons.luggage][t.mode.index],
              teal,
            ),
            title: Text(t.mode.label),
            subtitle: Text(
              '${t.stay} · Checkout ${stamp(context, t.checkout)}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => go(2),
          ),
          padding: 10,
        ),
      ],
    );
  }
}

class _StatusCount extends StatelessWidget {
  const _StatusCount(this.status, this.count, {required this.onTap});
  final PackStatus status;
  final int count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: tint(color),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(statusIcon(status), size: 16, color: color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '$count ${status.label}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
