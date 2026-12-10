import 'package:flutter/material.dart';
import '../../../core/theme/solo_theme.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

const tripGreen = Color(0xFF00695C);
const tripMint = Color(0xFFE1F3E8);
const tripCream = Color(0xFFFAF8F1);

/// Local to Trip Planning. Never changes the application's global theme.
ThemeData tripPlanningTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: tripGreen,
    brightness: Brightness.light,
    primary: tripGreen,
    surface: Colors.white,
    onSurface: const Color(0xFF142D28),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: tripCream,
    snackBarTheme: feedbackSnackBarTheme(scheme),
    appBarTheme: const AppBarTheme(
      backgroundColor: tripGreen,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8DF)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFC4D9CC)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: tripMint,
      side: const BorderSide(color: Color(0xFFC4D9CC)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );
}

/// Scenic district header using existing, bundled SoloMate images.
class TripHero extends StatelessWidget {
  const TripHero({
    super.key,
    required this.title,
    required this.subtitle,
    this.district,
  });
  final String title;
  final String subtitle;
  final String? district;
  static String imageFor(String? district) {
    final name = district?.toLowerCase() ?? '';
    if (name.contains('kandy')) return 'assets/images/home/dest_kandy.jpg';
    if (name.contains('galle')) return 'assets/images/home/dest_galle.jpg';
    if (name.contains('badulla') || name.contains('ella'))
      return 'assets/images/home/dest_ella.jpg';
    return 'assets/images/home/home_explore_banner.jpg';
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 108,
    width: double.infinity,
    child: Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: tripGreen),
        Image.asset(
          imageFor(district),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const ColoredBox(color: tripGreen),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xE0003029), Color(0x44003029)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  height: 1.08,
                ),
              ),
              const SizedBox(height: 5),
              AppText(subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Rounded local primary action; keeps callbacks, loading and disabled states.
class TripActionButton extends StatelessWidget {
  const TripActionButton({
    super.key,
    required this.label,
    this.onPressed,
    this.secondary = false,
    this.isLoading = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool secondary;
  final bool isLoading;
  @override
  Widget build(BuildContext context) {
    final action = isLoading ? null : onPressed;
    final content = isLoading
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : AppText(label, textAlign: TextAlign.center);
    if (secondary) {
      return OutlinedButton(
        onPressed: action,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: tripGreen,
          side: const BorderSide(color: tripGreen),
          shape: const StadiumBorder(),
        ),
        child: content,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: action == null
            ? null
            : const LinearGradient(
                colors: [Color(0xFF00A185), Color(0xFF00584D)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: FilledButton(
        onPressed: action,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: Colors.white,
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: const Color(0xFFDCE5DF),
          disabledForegroundColor: const Color(0xFF65736B),
          shape: const StadiumBorder(),
        ),
        child: content,
      ),
    );
  }
}
