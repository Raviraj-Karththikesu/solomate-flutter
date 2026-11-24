abstract final class SoloSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

abstract final class SoloRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double pill = 999;
}

abstract final class SoloDimensions {
  static const double minimumTouchTarget = 48;
  static const double buttonHeight = 48;
  static const double inputHeight = 56;
  static const double iconSize = 24;
  static const double screenPadding = 16;
}

abstract final class SoloMotion {
  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 350);
}
