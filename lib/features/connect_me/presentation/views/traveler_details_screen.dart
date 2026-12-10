import 'chat_conversation_screen.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';
import '../../../../shared/widgets/profile_photo_avatar.dart';

import '../../../../shared/widgets/api_image.dart';

import '../connect_me_controller.dart';
import 'request_received_screen.dart';
import '../widgets/traveler_card.dart';

import 'request_sent_screen.dart';

class TravelerDetailsScreen extends StatefulWidget {
  const TravelerDetailsScreen({
    super.key,
    required this.traveler,
    this.isConnected = false,
    this.tripMatchScore,
  });

  final TravelerCardData traveler;
  final bool isConnected;
  final int? tripMatchScore;

  @override
  State<TravelerDetailsScreen> createState() => _TravelerDetailsScreenState();
}

class _TravelerDetailsScreenState extends State<TravelerDetailsScreen> {
  TravelerCardData? _profile;
  bool _profileRequested = false;

  TravelerCardData get traveler => _profile ?? widget.traveler;

  TravelerRelation? get _relation {
    final id = widget.traveler.id;
    final live = ConnectMeScope.maybeOf(context);

    return live == null || id == null ? null : live.relationOf(id);
  }

  bool get _connected =>
      widget.isConnected || _relation == TravelerRelation.connected;

  bool get _requestReceived => _relation == TravelerRelation.requestReceived;

  bool get _pending =>
      _requestPending || _relation == TravelerRelation.requestSent;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final live = ConnectMeScope.maybeOf(context);
    if (live == null || _profileRequested || widget.traveler.id == null) return;
    _profileRequested = true;
    live.profile(widget.traveler).then((full) {
      if (mounted) setState(() => _profile = full);
    });
  }

  static const Color forest = Color(0xFF073F2C);
  static const Color cream = Color(0xFFFAF8F1);
  static const Color sage = Color(0xFFE8F3E7);

  ImageProvider? get _travelerPhoto {
    final photo = traveler.photoUrl;
    if (photo == null || photo.isEmpty) return null;

    return photo.startsWith('assets/') ? AssetImage(photo) : apiImage(photo);
  }

  bool _requestPending = false;

  final Set<String> _selectedReasons = <String>{};

  void _toggleReason(String reason) {
    setState(() {
      if (!_selectedReasons.add(reason)) {
        _selectedReasons.remove(reason);
      }
    });
  }

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _sendRequest(BuildContext _) async {
    final live = ConnectMeScope.maybeOf(context);
    final id = traveler.id;

    if (live != null && id != null) {
      if (_requestReceived) {
        await Navigator.of(context).push<bool>(
          connectMeRoute<bool>(
            context,
            (_) => RequestReceivedScreen(traveler: traveler),
          ),
        );
        return;
      }
      if (!_connected && !_pending) {
        try {
          await live.sendRequest(id);
        } on Object catch (error) {
          if (mounted) _say(ConnectMeController.explain(error));
          return;
        }
        if (!mounted) return;
      }
    }

    if (_connected) {
      await Navigator.of(context).push<void>(
        connectMeRoute<void>(
          context,
          (_) => ChatConversationScreen(traveler: traveler),
        ),
      );
      return;
    }
    if (!_pending) {
      setState(() => _requestPending = true);
    }

    final cancelled = await Navigator.of(context).push<bool>(
      connectMeRoute<bool>(
        context,
        (_) => RequestSentScreen(traveler: traveler),
      ),
    );

    if (!mounted) return;

    if (cancelled == true) {
      if (live != null && id != null) {
        try {
          await live.cancelRequestTo(id);
        } on Object catch (error) {
          if (mounted) _say(ConnectMeController.explain(error));
          return;
        }
      }
      if (!mounted) return;
      setState(() => _requestPending = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('Connection request cancelled')),
      );
    }
  }

  IconData _interestIcon(String interest) {
    final value = interest.trim().toLowerCase();

    if (value.contains('photo')) {
      return Icons.camera_alt_outlined;
    }

    if (value.contains('hik') || value.contains('trek')) {
      return Icons.hiking;
    }

    if (value.contains('mountain')) {
      return Icons.terrain;
    }

    if (value.contains('food')) {
      return Icons.restaurant_outlined;
    }

    if (value.contains('beach')) {
      return Icons.beach_access_outlined;
    }

    if (value.contains('cycl') || value.contains('bik')) {
      return Icons.directions_bike;
    }

    if (value.contains('nature')) {
      return Icons.eco_outlined;
    }

    if (value.contains('culture')) {
      return Icons.account_balance_outlined;
    }

    return Icons.explore_outlined;
  }

  Widget _reasonCard(String reason, IconData icon) {
    final selected = _selectedReasons.contains(reason);

    return Semantics(
      button: true,
      selected: selected,
      child: SizedBox(
        height: 94,
        child: Material(
          color: selected ? sage : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: selected
                  ? const Color(0xFF159447)
                  : const Color(0xFFDDE6D8),
              width: selected ? 1.8 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _toggleReason(reason),
            child: Stack(
              children: [
                Positioned(
                  top: 7,
                  right: 7,
                  child: Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked,
                    size: 16,
                    color: selected
                        ? const Color(0xFF159447)
                        : const Color(0xFFB8C4B5),
                  ),
                ),
                Positioned.fill(
                  top: 18,
                  bottom: 6,
                  left: 5,
                  right: 5,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 23, color: const Color(0xFF159447)),
                      const SizedBox(height: 5),
                      Flexible(
                        child: Text(
                          reason,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                            color: forest,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: forest,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: cream,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Color(0xFF087C35), Color(0xFF54B83C)],
              ),
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF159447).withValues(alpha: 0.22),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _sendRequest(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 17,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _connected
                          ? const _ReferenceChatIcon(
                              color: Colors.white,
                              size: 27,
                            )
                          : Icon(
                              _connected
                                  ? Icons.chat_bubble_outline_rounded
                                  : _requestReceived
                                  ? Icons.mark_email_unread_outlined
                                  : _pending
                                  ? Icons.schedule_rounded
                                  : Icons.send_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          _connected
                              ? 'Start Chat'
                              : _requestReceived
                              ? 'Review Request'
                              : _pending
                              ? 'View Pending Request'
                              : 'Send Connection Request',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            SizedBox(
              height: 198 + MediaQuery.viewPaddingOf(context).top,
              child: Stack(
                children: [
                  Positioned.fill(
                    bottom: 12,
                    child: ClipPath(
                      clipper: _TravelerHeroWaveClipper(),
                      child: Image.asset(
                        'assets/images/connect_me/traveler_details_banner.png',
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                      ),
                    ),
                  ),
                  Positioned(
                    top: MediaQuery.viewPaddingOf(context).top + 8,
                    left: 16,
                    right: 16,
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: const Color(0xFF073F2C)
                              .withValues(alpha: 0.48),
                          child: IconButton(
                            tooltip: 'Back',
                            icon: const Icon(
                              Icons.arrow_back,
                              color: Colors.white,
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Spacer(),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 25,
                    bottom: 0,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(
                                color: forest.withValues(alpha: 0.15),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ProfilePhotoAvatar(
                            travelerId: traveler.id,
                            radius: 60,
                            backgroundColor: sage,
                            foregroundImage: _travelerPhoto,
                            onForegroundImageError: _travelerPhoto == null
                                ? null
                                : (_, _) {},
                            child: const Icon(
                              Icons.person_outline,
                              size: 48,
                              color: forest,
                            ),
                          ),
                        ),
                        if (traveler.isOnline)
                          Positioned(
                            right: 4,
                            bottom: 5,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: const Color(0xFF25C83A),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 3,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (traveler.isVerified)
                    Positioned(
                      left: 158,
                      right: 12,
                      bottom: 25,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF5D3),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified_user_rounded,
                                color: Color(0xFF159447),
                                size: 18,
                              ),
                              SizedBox(width: 5),
                              Flexible(
                                child: AppText(
                                  'Verified Traveler',
                                  style: TextStyle(
                                    color: forest,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Transform.translate(
              offset: Offset.zero,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 10),
                    Text(
                      traveler.name,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        color: forest,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        if (traveler.subtitle.toLowerCase().contains(
                          'sri lanka',
                        ))
                          const Text(
                            '\u{1F1F1}\u{1F1F0}',
                            style: TextStyle(fontSize: 20),
                          )
                        else if (traveler.subtitle.toLowerCase().contains(
                          'india',
                        ))
                          const Text(
                            '\u{1F1EE}\u{1F1F3}',
                            style: TextStyle(fontSize: 20),
                          )
                        else
                          const Icon(Icons.public, size: 19, color: forest),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            traveler.subtitle,
                            style: const TextStyle(
                              fontSize: 15,
                              color: forest,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (traveler.rating != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFF5A623),
                            size: 24,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            traveler.rating!.toStringAsFixed(1),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF92501D),
                            ),
                          ),
                          if (traveler.reviewCount != null)
                            Text(
                              ' (${traveler.reviewCount} reviews)',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.black87,
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (traveler.biography?.trim().isNotEmpty == true) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2EEE2),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE8E3D6)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.format_quote_rounded,
                              color: Color(0xFF159447),
                              size: 24,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                traveler.biography!,
                                style: const TextStyle(
                                  fontSize: 14,
                                  height: 1.3,
                                  color: forest,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F3E7),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFD6E7D2)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _sectionTitle('Interest Match'),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.calendar_month_outlined,
                                      color: Color(0xFF159447),
                                      size: 21,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        widget.tripMatchScore != null
                                            ? 'Trip Match at selection: ${widget.tripMatchScore}%'
                                            : traveler.tripLabel ?? 'No trip shared',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: forest,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  traveler.tripMatchPercentage == null
                                      ? 'Match unavailable'
                                      : 'Shared interest compatibility',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: forest,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (traveler.tripMatchPercentage != null &&
                              traveler.tripMatchPercentage! >= 0 &&
                              traveler.tripMatchPercentage! <= 100) ...[
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 48,
                              height: 48,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Positioned.fill(
                                    child: CircularProgressIndicator(
                                      value:
                                          traveler.tripMatchPercentage! / 100,
                                      strokeWidth: 4,
                                      strokeCap: StrokeCap.round,
                                      backgroundColor: const Color(0xFFCFDFC8),
                                      color: const Color(0xFF159447),
                                    ),
                                  ),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${traveler.tripMatchPercentage}%',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: forest,
                                        ),
                                      ),
                                      const AppText(
                                        'Match',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: forest,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle('Travel Interests'),
                        const SizedBox(height: 8),
                        if (traveler.interests.isEmpty)
                          const AppText('No interests shared')
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: traveler.interests.map((interest) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE8F3E7),
                                  borderRadius: BorderRadius.circular(30),
                                  border: Border.all(
                                    color: const Color(0xFFD8E8D3),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _interestIcon(interest),
                                      size: 19,
                                      color: const Color(0xFF159447),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        interest,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: forest,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle('Why Connect?'),
                        const SizedBox(height: 5),
                        const AppText(
                          'Select your reasons to connect',
                          style: TextStyle(
                            fontSize: 12,
                            color: forest,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _reasonCard(
                                'Same Destination',
                                Icons.location_on_outlined,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _reasonCard(
                                'Same Travel Dates',
                                Icons.calendar_month_outlined,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _reasonCard(
                                'Similar Interests',
                                Icons.groups_outlined,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TravelerHeroWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - 12)
      ..cubicTo(
        size.width * 0.78,
        size.height - 62,
        size.width * 0.67,
        size.height + 22,
        size.width * 0.43,
        size.height - 18,
      )
      ..quadraticBezierTo(
        size.width * 0.16,
        size.height - 60,
        0,
        size.height - 10,
      )
      ..close();
  }

  @override
  bool shouldReclip(covariant _TravelerHeroWaveClipper oldClipper) {
    return false;
  }
}

class _ReferenceChatIcon extends StatelessWidget {
  const _ReferenceChatIcon({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ReferenceChatPainter(color),
    );
  }
}

class _ReferenceChatPainter extends CustomPainter {
  const _ReferenceChatPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 32, size.height / 32);

    final outline = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bubble = Path()
      ..moveTo(16, 3)
      ..cubicTo(33, 3, 33, 26, 16, 26)
      ..lineTo(12, 26)
      ..lineTo(5, 30)
      ..lineTo(6, 23)
      ..cubicTo(-3, 15, 3, 3, 16, 3)
      ..close();

    canvas.drawPath(bubble, outline);

    final dot = Paint()..color = color;

    for (final x in [10.0, 16.0, 22.0]) {
      canvas.drawCircle(Offset(x, 14.5), 1.6, dot);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ReferenceChatPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
