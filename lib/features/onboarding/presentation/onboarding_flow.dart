import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';

class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key, required this.onGetStarted});

  final VoidCallback onGetStarted;

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow>
    with WidgetsBindingObserver {
  static const _green = Color(0xFF159447);
  static const _cream = Color(0xFFFAF8F1);

  final PageController _controller = PageController();

  Timer? _timer;
  DateTime? _timerStartedAt;
  Duration _remaining = Duration.zero;

  bool _showSplash = true;
  bool _navigationLocked = false;

  int _currentPage = 0;

  static const _splashDuration = Duration(seconds: 3);
  static const _pageDuration = Duration(seconds: 4);

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _scheduleSplash();
  }

  void _scheduleSplash() {
    _schedule(_splashDuration, () {
      if (!mounted) return;

      setState(() {
        _showSplash = false;
        _currentPage = 0;
      });

      _schedulePageTimer(0);
    });
  }

  void _schedulePageTimer(int page) {
    if (page >= 2) {
      _cancelTimer();
      return;
    }

    _schedule(_pageDuration, () {
      if (!mounted || _showSplash || _navigationLocked) return;

      _goToPage(page + 1);
    });
  }

  void _schedule(Duration duration, VoidCallback action) {
    _timer?.cancel();

    _remaining = duration;
    _timerStartedAt = DateTime.now();

    _timer = Timer(duration, () {
      _timer = null;
      _timerStartedAt = null;
      _remaining = Duration.zero;

      if (mounted) action();
    });
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
    _timerStartedAt = null;
  }

  void _pauseTimer() {
    if (_timer == null || _timerStartedAt == null) return;

    final elapsed = DateTime.now().difference(_timerStartedAt!);

    _remaining = _remaining - elapsed;

    if (_remaining.isNegative) {
      _remaining = Duration.zero;
    }

    _cancelTimer();
  }

  void _resumeTimer() {
    if (!mounted || _navigationLocked) return;

    if (_showSplash) {
      _schedule(_remaining, () {
        if (!mounted) return;

        setState(() {
          _showSplash = false;
          _currentPage = 0;
        });

        _schedulePageTimer(0);
      });

      return;
    }

    if (_currentPage < 2 && _remaining > Duration.zero) {
      final page = _currentPage;

      _schedule(_remaining, () {
        if (!mounted || _currentPage != page) return;

        _goToPage(page + 1);
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _pauseTimer();
    } else if (state == AppLifecycleState.resumed) {
      _resumeTimer();
    }
  }

  void _goToPage(int page) {
    if (!mounted || _showSplash || _navigationLocked) return;

    final target = page.clamp(0, 2);

    if (target == _currentPage) return;

    _cancelTimer();

    if (!_controller.hasClients) return;

    _controller.animateToPage(
      target,
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeInOutCubic,
    );
  }

  void _handlePageChanged(int page) {
    if (!mounted) return;

    setState(() {
      _currentPage = page;
    });

    _cancelTimer();

    if (page < 2) {
      _schedulePageTimer(page);
    }
  }

  void _finishOnboarding() {
    if (_navigationLocked || !mounted) return;

    _navigationLocked = true;
    _cancelTimer();

    widget.onGetStarted();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancelTimer();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 550),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: _showSplash
              ? const _SplashScreen(key: ValueKey('splash'))
              : _buildOnboarding(),
        ),
      ),
    );
  }

  Widget _buildOnboarding() {
    return Column(
      key: const ValueKey('onboarding'),
      children: [
        const SizedBox(height: 12),
        const _BrandHeader(),
        Expanded(
          child: PageView(
            controller: _controller,
            onPageChanged: _handlePageChanged,
            physics: const PageScrollPhysics(),
            children: [_ExplorePage(), _ConnectPage(), _HelpPage()],
          ),
        ),
        _PageIndicator(currentPage: _currentPage),
        const SizedBox(height: 22),
        if (_currentPage == 2)
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 10),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton(
                key: const Key('onboarding_get_started'),
                onPressed: _finishOnboarding,
                style: FilledButton.styleFrom(
                  backgroundColor: _green,
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppText(
                      'Get Started',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(width: 12),
                    Icon(Icons.arrow_forward_rounded),
                  ],
                ),
              ),
            ),
          )
        else
          const SizedBox(height: 64),
        const _LandscapeFooter(height: 65),
      ],
    );
  }
}

// ------------------------------------------------------------
// SPLASH
// ------------------------------------------------------------

/// The same "Getting SoloMate ready..." screen, on its own (used while the
/// app checks for a saved sign-in).
class SoloSplashScreen extends StatelessWidget {
  const SoloSplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: _OnboardingFlowState._cream,
      body: SafeArea(child: _SplashScreen()),
    );
  }
}

class _SplashScreen extends StatefulWidget {
  const _SplashScreen({super.key});

  @override
  State<_SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<_SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loader;

  @override
  void initState() {
    super.initState();

    _loader = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _loader.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/onboarding/splash_background.jpg',
            fit: BoxFit.cover,
            alignment: Alignment.center,
            filterQuality: FilterQuality.high,
            semanticLabel: 'Sri Lankan mountain landscape, traveler and train',
          ),
        ),
        Positioned(
          top: 55,
          left: 25,
          right: 25,
          child: Column(
            children: [
              Image.asset(
                'assets/branding/logo/solomate_logo.png',
                width: 230,
                height: 115,
                fit: BoxFit.contain,
                semanticLabel: 'SoloMate logo',
              ),
              const SizedBox(height: 8),
              const Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.7,
                    color: Color(0xFF07152D),
                  ),
                  children: [
                    TextSpan(text: 'TRAVEL  '),
                    TextSpan(
                      text: '•',
                      style: TextStyle(color: Color(0xFF159447)),
                    ),
                    TextSpan(text: '  EXPLORE  '),
                    TextSpan(
                      text: '•',
                      style: TextStyle(color: Color(0xFF159447)),
                    ),
                    TextSpan(text: '  CONNECT  '),
                    TextSpan(
                      text: '•',
                      style: TextStyle(color: Color(0xFF159447)),
                    ),
                    TextSpan(text: '  HELP'),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 7),
              const _SplashGreenSwoosh(width: 155),
              const SizedBox(height: 13),
              AppText(
                'Your Solo Travel\nPartner in Sri Lanka',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'SoloMateDancingScript',
                  color: Color(0xFF073F2C),
                  fontSize: 27,
                  height: 1.08,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 1),
              const _SplashGreenSwoosh(width: 155),
            ],
          ),
        ),
        Positioned(
          bottom: 65,
          left: 0,
          right: 0,
          child: Column(
            children: [
              RotationTransition(
                turns: _loader,
                child: const SizedBox(
                  height: 43,
                  width: 43,
                  child: CircularProgressIndicator(
                    strokeWidth: 5,
                    valueColor: AlwaysStoppedAnimation(Color(0xFFC9EC74)),
                    backgroundColor: Colors.white54,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const AppText(
                'Getting SoloMate ready...',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------
class _SplashGreenSwoosh extends StatelessWidget {
  const _SplashGreenSwoosh({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: 12,
      child: CustomPaint(painter: const _SplashGreenSwooshPainter()),
    );
  }
}

class _SplashGreenSwooshPainter extends CustomPainter {
  const _SplashGreenSwooshPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF8BD800)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(size.width * 0.05, size.height * 0.82)
      ..quadraticBezierTo(
        size.width * 0.48,
        size.height * 0.95,
        size.width * 0.95,
        size.height * 0.20,
      );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SplashGreenSwooshPainter oldDelegate) {
    return false;
  }
}

// BRAND HEADER
// ------------------------------------------------------------

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 94,
      child: Image.asset(
        'assets/branding/logo/solomate_logo.png',
        width: 165,
        fit: BoxFit.contain,
        semanticLabel: 'SoloMate',
      ),
    );
  }
}

// ------------------------------------------------------------
// EXPLORE PAGE
// ------------------------------------------------------------

class _ExplorePage extends StatelessWidget {
  const _ExplorePage();

  @override
  Widget build(BuildContext context) {
    return const _OnboardingContent(
      hero: _ExploreIllustration(),
      title: 'Explore Places\nby Your Interests',
      highlighted: 'Your Interests',
      description: 'Search for a place or choose a district in Sri Lanka and explore what you love: food, culture, hiking and more.',
    );
  }
}

class _ConnectPage extends StatelessWidget {
  const _ConnectPage();

  @override
  Widget build(BuildContext context) {
    return const _OnboardingContent(
      hero: _ConnectIllustration(),
      title: 'Find & Connect\nwith Solo Travelers',
      highlighted: 'Solo Travelers',
      description: 'Discover, connect and travel together with like-minded solo travelers across Sri Lanka.',
    );
  }
}

class _HelpPage extends StatelessWidget {
  const _HelpPage();

  @override
  Widget build(BuildContext context) {
    return const _OnboardingContent(
      hero: _HelpIllustration(),
      title: 'Get Help\nWhen You Need It',
      highlighted: 'Need It',
      description: 'In any situation, use HelpMe to find and request quick assistance from nearby SoloMate users on the map.',
    );
  }
}

class _OnboardingContent extends StatelessWidget {
  const _OnboardingContent({
    required this.hero,
    required this.title,
    required this.highlighted,
    required this.description,
  });

  final Widget hero;
  final String title;
  final String highlighted;
  final String description;

  TextSpan _titleSpan() {
    final lines = title.split('\n');
    final firstLine = lines.isNotEmpty ? lines.first : title;
    final lastLine = lines.length > 1 ? lines.sublist(1).join('\n') : '';
    final index = lastLine.indexOf(highlighted);

    const base = TextStyle(
      color: Color(0xFF0B1231),
      fontSize: 32,
      height: 1.12,
      fontWeight: FontWeight.w900,
    );
    const highlight = TextStyle(
      color: Color(0xFF087B50),
      backgroundColor: Color(0xFFC9EC74),
      fontWeight: FontWeight.w900,
    );

    if (index < 0 || highlighted.isEmpty) {
      return TextSpan(text: title, style: base);
    }

    return TextSpan(
      style: base,
      children: [
        TextSpan(text: '$firstLine\n'),
        if (index > 0) TextSpan(text: lastLine.substring(0, index)),
        TextSpan(text: highlighted, style: highlight),
        if (index + highlighted.length < lastLine.length)
          TextSpan(text: lastLine.substring(index + highlighted.length)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableHeight = constraints.maxHeight;
        final heroHeight = (availableHeight * 0.60)
            .clamp(0.0, 320.0)
            .toDouble();
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  const SizedBox(height: 2),
                  SizedBox(
                    height: heroHeight,
                    width: double.infinity,
                    child: hero,
                  ),
                  const SizedBox(height: 15),
                  Text.rich(_titleSpan(), textAlign: TextAlign.center),
                  const SizedBox(height: 10),
                  Text(
                    description,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF10182E),
                      fontSize: 17,
                      height: 1.42,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PageIndicator extends StatelessWidget {
  const _PageIndicator({required this.currentPage});

  final int currentPage;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(
            3,
            (index) => AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 5),
              height: 12,
              width: 13,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: currentPage == index
                    ? const Color(0xFF087B50)
                    : const Color(0xFFD7D9D8),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------
// EXPLORE ILLUSTRATION
// ------------------------------------------------------------

class _ExploreIllustration extends StatelessWidget {
  const _ExploreIllustration();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const chipHeight = 84.0;
        const chipSpacing = 8.0;

        final availableImageHeight =
            constraints.maxHeight - chipHeight - chipSpacing;

        final imageHeight = availableImageHeight.clamp(0.0, 240.0).toDouble();
        return Column(
          children: [
            SizedBox(
              height: imageHeight,
              width: double.infinity,
              child: Image.asset(
                'assets/onboarding/onboarding_explore_transparent.png',
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
                semanticLabel: 'Sigiriya destination with Explore Sri Lanka search and location badge',
              ),
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                const spacing = 9.0;
                final chipWidth = ((constraints.maxWidth - spacing * 3) / 4)
                    .clamp(54.0, 66.0);

                return Wrap(
                  alignment: WrapAlignment.center,
                  spacing: spacing,
                  children: [
                    _InterestChip(
                      width: chipWidth,
                      icon: Icons.restaurant,
                      label: 'Food',
                      color: Color(0xFFFFE6D9),
                      iconColor: Colors.deepOrange,
                    ),
                    _InterestChip(
                      width: chipWidth,
                      icon: Icons.account_balance,
                      label: 'Cultural',
                      color: Color(0xFFECE0FF),
                      iconColor: Colors.deepPurple,
                    ),
                    _InterestChip(
                      width: chipWidth,
                      icon: Icons.hiking,
                      label: 'Hiking',
                      color: Color(0xFFE0F5DE),
                      iconColor: Color(0xFF159447),
                    ),
                    _InterestChip(
                      width: chipWidth,
                      icon: Icons.nature,
                      label: 'Nature',
                      color: Color(0xFFDDF5F4),
                      iconColor: Color(0xFF087B83),
                    ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _InterestChip extends StatelessWidget {
  const _InterestChip({
    required this.width,
    required this.icon,
    required this.label,
    required this.color,
    required this.iconColor,
  });

  final double width;
  final IconData icon;
  final String label;
  final Color color;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconColor, size: 27),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _ConnectIllustration extends StatelessWidget {
  const _ConnectIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Image.asset(
        'assets/onboarding/onboarding_connect_transparent.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        semanticLabel:
            'Two solo travelers with ConnectMe badge and traveler avatars',
      ),
    );
  }
}

class _HelpIllustration extends StatelessWidget {
  const _HelpIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Image.asset(
        'assets/onboarding/onboarding_help_transparent.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        semanticLabel:
            'HelpMe map with location pin and nearby traveler profiles',
      ),
    );
  }
}

class _LandscapeFooter extends StatelessWidget {
  const _LandscapeFooter({this.height = 65});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: const CustomPaint(painter: _FooterPainter()),
    );
  }
}

// ------------------------------------------------------------
// CUSTOM PAINTERS
// ------------------------------------------------------------

class _FooterPainter extends CustomPainter {
  const _FooterPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final layers = [
      (0.20, const Color(0xFFD5F4E5)),
      (0.44, const Color(0xFFB6EAD1)),
      (0.67, const Color(0xFF90DDBE)),
    ];

    for (final (height, color) in layers) {
      final paint = Paint()..color = color;

      canvas.drawPath(
        Path()
          ..moveTo(0, size.height * height)
          ..quadraticBezierTo(
            size.width * 0.20,
            size.height * (height - 0.32),
            size.width * 0.45,
            size.height * (height + 0.10),
          )
          ..quadraticBezierTo(
            size.width * 0.72,
            size.height * (height + 0.30),
            size.width,
            size.height * (height - 0.07),
          )
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
