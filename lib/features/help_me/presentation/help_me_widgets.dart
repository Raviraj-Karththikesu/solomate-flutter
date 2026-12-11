import 'dart:async';
import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/help_models.dart';
import '../../../core/theme/solo_colors.dart';

const _green = Color(0xFF159447);
const _lime = Color(0xFFC9EC74);

/// Picks an icon for a directory entry from its name. Only the icon is chosen
/// here; the number and wording always come from the server.
IconData emergencyIcon(String name) {
  final text = name.toLowerCase();

  if (text.contains('ambulance') || text.contains('medical')) {
    return Icons.local_hospital;
  }
  if (text.contains('fire')) return Icons.local_fire_department;
  if (text.contains('police')) return Icons.local_police;
  if (text.contains('disaster') || text.contains('flood')) {
    return Icons.warning_amber;
  }
  if (text.contains('women')) return Icons.woman;
  if (text.contains('child')) return Icons.child_care;
  if (text.contains('tourist')) return Icons.luggage;

  return Icons.phone_in_talk;
}

/// "Emergency Contacts (Sri Lanka)" from the approved HelpMe home. Shown only
/// when the server returns a verified directory; otherwise an honest note.
final class EmergencyGrid extends StatelessWidget {
  const EmergencyGrid({super.key, required this.contacts});

  final List<Map<String, Object?>> contacts;

  @override
  Widget build(BuildContext context) {
    if (contacts.isEmpty) {
      return Container(
        key: const Key('emergency_unavailable'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFDE8E7),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.emergency, color: Color(0xFFB3261E)),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'The verified emergency directory is not available yet. '
                'In danger, call your local emergency services directly. '
                'HelpMe never contacts them for you.',
                style: TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.emergency, color: Color(0xFFB3261E), size: 20),
                SizedBox(width: 8),
                AppText(
                  'Emergency Contacts (Sri Lanka)',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.05,
              children: [
                for (final contact in contacts)
                  _EmergencyTile(
                    name: '${contact['name'] ?? ''}',
                    number: '${contact['phoneNumber'] ?? ''}',
                    description: '${contact['description'] ?? ''}',
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

final class _EmergencyTile extends StatelessWidget {
  const _EmergencyTile({
    required this.name,
    required this.number,
    required this.description,
  });

  final String name;
  final String number;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFDF1F0),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('emergency_$name'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => EmergencyDetailScreen(
              name: name,
              number: number,
              description: description,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(emergencyIcon(name), color: const Color(0xFFB3261E)),
              const SizedBox(height: 4),
              Text(
                name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                number,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFB3261E),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Journey H8: one emergency service, its number, Call and Copy, and what to
/// tell the operator.
final class EmergencyDetailScreen extends StatelessWidget {
  const EmergencyDetailScreen({
    super.key,
    required this.name,
    required this.number,
    required this.description,
  });

  final String name;
  final String number;
  final String description;

  Future<void> _call(BuildContext context) async {
    final uri = Uri(scheme: 'tel', path: number.replaceAll(' ', ''));
    var launched = false;

    try {
      launched = await launchUrl(uri);
    } on Object {
      launched = false;
    }

    if (!launched && context.mounted) {
      SoloNotice.of(context).show(
        NoticeMessage(kind: NoticeKind.error, content: Text('Could not open the dialler. Call $number.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const AppText('HelpMe')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Icon(emergencyIcon(name), color: const Color(0xFFB3261E), size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 18),
              decoration: BoxDecoration(
                color: const Color(0xFFFDF1F0),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                number,
                key: const Key('emergency_number'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFB3261E),
                ),
              ),
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(description, textAlign: TextAlign.center),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const Key('emergency_call'),
              onPressed: () => _call(context),
              icon: const Icon(Icons.call),
              label: Text('Call $number'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('emergency_copy'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: number));
                if (context.mounted) {
                  SoloNotice.of(context).show(
                    const NoticeMessage(kind: NoticeKind.success, content: AppText('Number copied.')),
                  );
                }
              },
              icon: const Icon(Icons.copy),
              label: const AppText('Copy Number'),
            ),
            const SizedBox(height: 24),
            const Text(
              'What to tell the operator',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            for (final line in const [
              'Your exact location (street, landmark, town).',
              'What happened and what kind of help you need.',
              'How many people need help.',
              'Stay on the line until the operator ends the call.',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.check_circle, size: 18, color: _green),
                    const SizedBox(width: 8),
                    Expanded(child: Text(line)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// H2: Search status and request expiry, not a predicted helper arrival.
final class SearchingPanel extends StatefulWidget {
  const SearchingPanel({super.key, required this.status, this.expiresAt});

  final DateTime? expiresAt;
  final int status;

  @override
  State<SearchingPanel> createState() => _SearchingPanelState();
}

final class _SearchingPanelState extends State<SearchingPanel> {
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _syncClock();
  }

  @override
  void didUpdateWidget(covariant SearchingPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expiresAt != widget.expiresAt) _syncClock();
  }

  void _syncClock() {
    _clock?.cancel();
    if (widget.expiresAt == null || !widget.expiresAt!.isAfter(DateTime.now())) return;
    _clock = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {});
      if (!widget.expiresAt!.isAfter(DateTime.now())) timer.cancel();
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final waiting = widget.status == HelpStatus.waitingAcceptance;
    final remainingMs = widget.expiresAt?.difference(DateTime.now()).inMilliseconds;
    final seconds = remainingMs == null ? null : (remainingMs <= 0 ? 0 : (remainingMs + 999) ~/ 1000);
    final deadlineReached = seconds == 0;

    Widget step(String label, _StepState state) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        switch (state) {
          _StepState.done => const Icon(Icons.check_circle, color: _green, size: 20),
          _StepState.active => SizedBox(width: 20, height: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: colors.primary)),
          _StepState.todo => Icon(Icons.radio_button_unchecked, color: colors.onSurfaceVariant, size: 20),
        },
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: TextStyle(fontSize: 13,
          fontWeight: state == _StepState.active ? FontWeight.w700 : FontWeight.w400,
          color: state == _StepState.todo ? colors.onSurfaceVariant : colors.onSurface))),
      ]),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(
            width: 52, height: 52,
            decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(16)),
            child: Icon(Icons.volunteer_activism, color: colors.onPrimaryContainer, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(waiting ? 'Waiting for acceptance' : 'Searching for a nearby helper',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: colors.onSurface)),
            const SizedBox(height: 4),
            Text(deadlineReached ? 'Checking server status…' : 'We are asking eligible nearby travelers.',
              style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant)),
          ])),
        ]),
        if (seconds != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: colors.surfaceContainerHighest, borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.schedule, color: colors.primary, size: 20),
                const SizedBox(width: 8),
                const Expanded(child: AppText('Search time remaining')),
                Text('${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
                  key: const Key('help_search_countdown'),
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: colors.onSurface)),
              ]),
              const SizedBox(height: 4),
              Text(deadlineReached ? 'Search deadline reached. Checking server status…' : 'The request expires automatically if nobody accepts.',
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant)),
            ]),
          ),
        ] else ...[
          const SizedBox(height: 8),
          Text('The request expires automatically if nobody accepts.', style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant)),
        ],
        const SizedBox(height: 10),
        step('Help Request Created', _StepState.done),
        step('Finding Nearby Helpers', waiting ? _StepState.done : _StepState.active),
        step('Waiting for Acceptance', waiting ? _StepState.active : _StepState.todo),
      ],
    );
  }
}

enum _StepState { done, active, todo }

/// "Request Progress": Request Sent, Accepted by Helper, On the Way, Arrived,
/// Completed. Mapped only from the server's status.
final class RequestProgress extends StatelessWidget {
  const RequestProgress({super.key, required this.status});

  final int status;

  int get _reached => switch (status) {
    HelpStatus.accepted => 1,
    HelpStatus.onTheWay => 2,
    HelpStatus.arrived => 3,
    HelpStatus.completed => 4,
    _ => 0,
  };

  @override
  Widget build(BuildContext context) {
    const labels = [
      'Request Sent',
      'Accepted by Helper',
      'On the Way',
      'Arrived',
      'Completed',
    ];

    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(bottom: 26),
                color: i <= _reached ? _green : SoloColors.border,
              ),
            ),
          Column(
            children: [
              CircleAvatar(
                radius: 11,
                backgroundColor: i <= _reached ? _green : SoloColors.border,
                child: Icon(
                  i < _reached || (i == 4 && _reached == 4)
                      ? Icons.check
                      : Icons.circle,
                  size: i <= _reached ? 13 : 6,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: 54,
                child: Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: i == _reached ? FontWeight.w800 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

const cancelReasons = [
  'I changed my mind',
  'I found help elsewhere',
  'I no longer need help',
  'Other',
];

/// H4: "Change your mind?" Returns the chosen reason (with the optional note),
/// or null to keep the request.
Future<String?> showCancelSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      var reason = cancelReasons.first;
      final note = TextEditingController();

      return StatefulBuilder(
        builder: (context, setLocal) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Change your mind?',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
              ),
              const SizedBox(height: 6),
              const Text(
                'If you no longer need assistance, you can cancel this request. '
                'A helper may not be told right away.',
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const Key('cancel_reason'),
                initialValue: reason,
                decoration: const InputDecoration(label: AppText('Reason (optional)')),
                items: [
                  for (final item in cancelReasons)
                    DropdownMenuItem(value: item, child: Text(item)),
                ],
                onChanged: (value) => setLocal(() => reason = value ?? reason),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('cancel_note'),
                controller: note,
                maxLength: 120,
                decoration: const InputDecoration(
                  label: AppText('Add a quick note (optional)'),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('cancel_keep'),
                      onPressed: () => Navigator.pop(sheetContext),
                      child: const AppText('Keep Request'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const Key('cancel_confirm'),
                      onPressed: () {
                        final extra = note.text.trim();
                        Navigator.pop(
                          sheetContext,
                          extra.isEmpty ? reason : '$reason: $extra',
                        );
                      },
                      child: const AppText('Cancel Request'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// H5 / H7 banner: a big tick, a title and a line.
final class OutcomeBanner extends StatelessWidget {
  const OutcomeBanner({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.check,
    this.color = _green,
  });

  final String title;
  final String message;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _lime.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: color,
            child: Icon(icon, color: Colors.white, size: 34),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
          ),
          const SizedBox(height: 4),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
