import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/solo_colors.dart';
import '../../core/theme/solo_palette.dart';
import 'pack_models.dart';

// Home palette, light/dark aware (see SoloColors).
Color get forest => SoloColors.brand;
Color get paper => SoloColors.background;
Color get ink => SoloColors.text;
const emerald = SoloPalette.emerald,
    teal = SoloPalette.emerald,
    gold = Color(0xffffc107),
    blue = Color(0xff2196f3),
    purple = Color(0xff8b5cf6),
    orange = Color(0xfff59e0b),
    red = Color(0xffe5484d);
const heroImage = 'assets/images/home/dest_ella.jpg';
const stayImage = 'assets/pack_checker/ella_guesthouse.jpg';
List<Color> get palette => [
  forest,
  blue,
  purple,
  orange,
  Color(0xff9b7100),
  Color(0xff546b61),
];
Color statusColor(PackStatus s) => palette[s.index];
IconData statusIcon(PackStatus s) => [
  Icons.check_circle,
  Icons.back_hand,
  Icons.bed,
  Icons.handshake,
  Icons.pending_actions,
  Icons.done_all,
][s.index];
IconData itemIcon(String name, String category) => switch (name.toLowerCase()) {
  'passport' || 'travel documents' => Icons.badge_outlined,
  'phone charger' => Icons.power_outlined,
  'power bank' => Icons.battery_charging_full,
  'clothes' => Icons.checkroom,
  'wallet' => Icons.account_balance_wallet_outlined,
  'medicine' => Icons.medical_services_outlined,
  'camera' => Icons.photo_camera_outlined,
  'water bottle' => Icons.water_drop_outlined,
  'headphones' => Icons.headphones,
  'laptop' => Icons.laptop,
  'sunglasses' => Icons.visibility_outlined,
  _ => switch (category) {
    'Documents' => Icons.description_outlined,
    'Electronics' => Icons.devices_other,
    'Clothing' => Icons.checkroom,
    'Health' => Icons.medical_services_outlined,
    'Valuables' => Icons.diamond_outlined,
    _ => Icons.inventory_2_outlined,
  },
};
String shortDate(BuildContext c, DateTime t) =>
    MaterialLocalizations.of(c).formatShortMonthDay(t);
String timeOf(BuildContext c, DateTime t) =>
    TimeOfDay.fromDateTime(t).format(c);
String stamp(BuildContext c, DateTime t) =>
    '${shortDate(c, t)} · ${timeOf(c, t)}';
Color tint(Color c) =>
    Color.alphaBlend(c.withValues(alpha: .14), SoloColors.surface);

class PackBox extends StatelessWidget {
  const PackBox(
    this.child, {
    super.key,
    this.padding = 16,
    this.color,
    this.border,
  });
  final Widget child;
  final double padding;
  final Color? color;
  final Color? border;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(
      color: color ?? SoloColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: border ?? SoloColors.border),
      boxShadow: const [
        BoxShadow(
          color: Color(0x09064e3b),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class PackHeading extends StatelessWidget {
  const PackHeading(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 9),
    child: Text(
      text,
      style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 19),
    ),
  );
}

class PackBadge extends StatelessWidget {
  const PackBadge(this.icon, this.color, {super.key, this.size = 44});
  final IconData icon;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: tint(color),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(icon, color: color, size: size * .55),
  );
}

class ItemBadge extends StatelessWidget {
  const ItemBadge(this.i, {super.key});
  final PackItem i;
  @override
  Widget build(BuildContext context) {
    final color = switch (i.category) {
      'Electronics' => const Color(0xffc35a1c),
      'Documents' => blue,
      'Health' => red,
      'Clothing' => purple,
      _ => teal,
    };
    if (i.photo != null) {
      try {
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            base64Decode(i.photo!),
            width: 44,
            height: 44,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                PackBadge(itemIcon(i.name, i.category), color),
          ),
        );
      } on FormatException {
        /* Use the category icon. */
      }
    }
    return PackBadge(itemIcon(i.name, i.category), color);
  }
}

Future<void> navigateTo(BuildContext context, PackPoint? p) async {
  if (p == null) return;
  final url = Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': '${p.lat},${p.lng}',
  });
  try {
    if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
  } on Object {
    /* Report unavailable navigation. */
  }
  if (context.mounted) {
    SoloNotice.of(
      context,
    ).show(const NoticeMessage(kind: NoticeKind.error, content: Text('Could not open directions.')));
  }
}

Future<T?> packSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: paper,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: builder(ctx),
        ),
      ),
    );
