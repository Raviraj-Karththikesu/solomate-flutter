import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../../../app/solo_services_scope.dart';
import '../../domain/help_models.dart';
import '../../infrastructure/help_me_api_repository.dart';
import '../widgets/help_me_cancel_sheet.dart';
import '../widgets/help_tracking.dart';
import 'help_me_arrived_screen.dart';
import 'help_me_cancelled_screen.dart';
import 'help_me_completed_screen.dart';
import 'help_me_matched_screen.dart';
import 'help_me_searching_screen.dart';

/// The traveler's live request, shown on the HelpMe screens Rathushayini
/// designed: Searching, Helper Matched (with the live map), Arrived, Completed
/// and Cancelled. The request is re-read every few seconds, so each screen
/// follows the server's status; every button calls the real API.
class HelpMeRequestFlow extends StatefulWidget {
  const HelpMeRequestFlow({
    super.key,
    required this.repository,
    required this.initial,
    this.categoryLabel,
  });

  final HelpMeApiRepository repository;
  final HelpRequest initial;
  final String Function(String code)? categoryLabel;

  @override
  State<HelpMeRequestFlow> createState() => _HelpMeRequestFlowState();
}

class _HelpMeRequestFlowState extends State<HelpMeRequestFlow> {
  late HelpRequest _request = widget.initial;
  Timer? _poll;
  HelpTrackingFeed? _feed;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(const Duration(seconds: 4), (_) => _reload());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _feed?.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      final latest = await widget.repository.request(_request.requestId);
      if (mounted) setState(() => _request = latest);
    } on Object {
      // Keep the last known state; the next poll tries again.
    }
    if (!_request.isActive) _poll?.cancel();
  }

  void _say(String text) {
    if (!mounted) return;
    SoloNotice.of(context).show(NoticeMessage(content: Text(text)));
  }

  Future<void> _act(Future<Object?> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await _reload();
    } on Object {
      _say('That did not work. Check your connection and try again.');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _cancel() async {
    final reason = await HelpMeCancelSheet.show(context);
    if (reason == null || !mounted) return;
    await _act(() => widget.repository.cancel(_request, reason: reason));
  }

  void _notAvailable() =>
      _say('Calling and messaging your helper are not available yet.');

  /// The tracking feed for the current assignment, created once it exists.
  HelpTrackingFeed? _trackingFor(HelpAssignment assignment) {
    final existing = _feed;
    if (existing != null && existing.assignmentId == assignment.assignmentId) {
      return existing;
    }
    existing?.dispose();
    final feed = HelpTrackingFeed(
      repository: widget.repository,
      assignmentId: assignment.assignmentId,
    );
    feed.start(
      context
          .dependOnInheritedWidgetOfExactType<SoloServicesScope>()
          ?.services
          .realtime,
    );
    _feed = feed;

    return feed;
  }

  String _label(String code) =>
      widget.categoryLabel?.call(code) ?? categoryLabel(code);

  @override
  Widget build(BuildContext context) {
    final request = _request;
    final assignment = request.assignment;
    final helperName = assignment == null || assignment.helperName.isEmpty
        ? 'Your helper'
        : assignment.helperName;

    switch (request.status) {
      case HelpStatus.searching:
      case HelpStatus.waitingAcceptance:
        return HelpMeSearchingScreen(
          key: const Key('flow_searching'),
          live: true,
          onCancel: _busy ? () {} : _cancel,
        );

      case HelpStatus.accepted:
      case HelpStatus.onTheWay:
        if (assignment == null) {
          return HelpMeSearchingScreen(onCancel: _cancel, live: true);
        }
        final feed = _trackingFor(assignment)!;

        return ListenableBuilder(
          listenable: feed,
          builder: (context, _) => _matched(request, helperName, feed),
        );

      case HelpStatus.arrived:
        return HelpMeArrivedScreen(
          key: const Key('flow_arrived'),
          helperName: helperName,
          arrivalConfirmed: true,
          onCall: _notAvailable,
          onMessage: _notAvailable,
          onComplete: _busy
              ? null
              : () => _act(() => widget.repository.complete(request)),
        );

      case HelpStatus.completed:
        return HelpMeCompletedScreen(
          key: const Key('flow_completed'),
          helperName: helperName,
          completionConfirmed: true,
          onCall: _notAvailable,
          onMessage: _notAvailable,
          onSubmitFeedback: (rating, feedback) => widget.repository
              .submitFeedback(request.requestId, rating, feedback),
          onBackToHelpMe: () => Navigator.of(context).pop(),
        );

      case HelpStatus.cancelled:
        return HelpMeCancelledScreen(
          key: const Key('flow_cancelled'),
          requestId: request.requestId,
          category: _label(request.categoryCode),
          helperNotified: assignment != null,
          cancellationConfirmed: true,
          onBackToHelpMe: () => Navigator.of(context).pop(),
          onRequestAgain: () => Navigator.of(context).pop(),
        );

      default:
        // Unfulfilled or expired: the HelpMe tab explains it and offers a new request.
        return Scaffold(
          appBar: AppBar(title: const AppText('HelpMe')),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                '${HelpStatus.label(request.status)}. '
                'Nobody was able to help this time. You can try again.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        );
    }
  }

  Widget _matched(
    HelpRequest request,
    String helperName,
    HelpTrackingFeed feed,
  ) {
    final tracking = feed.tracking;
    final onTheWay = request.status == HelpStatus.onTheWay;
    final Widget live;

    if (!onTheWay) {
      live = _placeholder(
        'Your helper will start sharing their location '
        'when they set off.',
      );
    } else if (tracking == null || !tracking.hasPosition) {
      live = _placeholder(
        feed.failed
            ? 'Live tracking is unavailable right now.'
            : 'Waiting for your helper\'s location...',
      );
    } else {
      live = Column(
        key: const Key('flow_live_map'),
        children: [
          if (feed.isStale)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text(
                'No recent update from your helper; this is the last position received.',
                key: Key('flow_tracking_stale'),
                style: TextStyle(fontSize: 12, color: Color(0xFF8A5A00)),
              ),
            ),
          HelperLiveMap(
            helper: LatLng(tracking.latitude!, tracking.longitude!),
            route: tracking.routePolyline == null
                ? const []
                : decodePolyline(tracking.routePolyline!),
            stale: feed.isStale,
            height: 200,
          ),
        ],
      );
    }

    final seconds = tracking?.remainingSeconds;
    final meters = tracking?.remainingMeters;
    final eta = tracking?.estimatedArrival;

    return HelpMeMatchedScreen(
      key: const Key('flow_matched'),
      helperName: helperName,
      statusLabel: HelpStatus.label(request.status),
      progressDone: onTheWay ? 3 : 2,
      liveTracking: live,
      etaLabel: eta != null
          ? helpClock(eta)
          : (seconds != null ? '${(seconds / 60).ceil()} min' : null),
      pickupLabel: request.locationLabel,
      distanceLabel: meters == null ? null : helpDistance(meters),
      onCancel: _busy ? () {} : _cancel,
    );
  }

  Widget _placeholder(String text) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFDDF6D7), Color(0xFFB6E4C5)],
      ),
      borderRadius: BorderRadius.circular(17),
    ),
    child: Text(
      text,
      key: const Key('flow_tracking_note'),
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 12, color: Color(0xFF607570)),
    ),
  );
}
