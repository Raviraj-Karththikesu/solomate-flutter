import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/solo_colors.dart';

class EmergencyServiceDetailsScreen extends StatelessWidget {
  const EmergencyServiceDetailsScreen({
    super.key,
    required this.title,
    required this.image,
    required this.number,
    required this.icon,
    required this.description,
  });

  final String title;
  final String image;
  final String number;
  final IconData icon;
  final String description;

  static Color get forest => SoloColors.brand;

  void _notice(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SoloColors.background,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(4),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFEF8),
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x18000000),
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: AspectRatio(
                                    aspectRatio: 3.0,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Image.asset(
                                          'assets/help_me/emergency/$image',
                                          fit: BoxFit.cover,
                                        ),
                                        Positioned(
                                          top: 6,
                                          left: 6,
                                          child: Material(
                                            color: const Color(0xCC06452D),
                                            shape: const CircleBorder(),
                                            child: IconButton(
                                              tooltip: 'Back',
                                              onPressed: () =>
                                                  Navigator.of(context).pop(),
                                              icon: const Icon(
                                                Icons.arrow_back,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(icon, color: Colors.red, size: 30),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        title,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 23,
                                          fontWeight: FontWeight.w900,
                                          color: forest,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE1F3D4),
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  child: Text(
                                    'Official Hotline (Sri Lanka)',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: forest,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFE9E3),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.call,
                                        size: 35,
                                        color: Colors.red,
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        number,
                                        style: const TextStyle(
                                          fontSize: 36,
                                          color: Colors.red,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  description,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: forest,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size.fromHeight(48),
                                  ),
                                  onPressed: () => _notice(
                                    context,
                                    'Dial $number using your phone. '
                                    'Direct calling is not connected yet.',
                                  ),
                                  icon: const Icon(Icons.call),
                                  label: Text('Call $number'),
                                ),
                                const SizedBox(height: 4),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: forest,
                                    minimumSize: const Size.fromHeight(46),
                                  ),
                                  onPressed: () async {
                                    await Clipboard.setData(
                                      ClipboardData(text: number),
                                    );
                                    if (context.mounted) {
                                      _notice(context, 'Number copied');
                                    }
                                  },
                                  icon: const Icon(Icons.copy),
                                  label: const Text('Copy Number'),
                                ),
                                const SizedBox(height: 7),
                                Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEAF4E2),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'What to tell the operator',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 17,
                                          color: forest,
                                        ),
                                      ),
                                      SizedBox(height: 5),
                                      Text('• Your current location.'),
                                      SizedBox(height: 4),
                                      Text(
                                        '• The type of emergency or help needed.',
                                      ),
                                      SizedBox(height: 4),
                                      Text('• Number of people who need help.'),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFFDDF3C0),
                                    foregroundColor: forest,
                                    minimumSize: const Size.fromHeight(48),
                                  ),
                                  onPressed: () => _notice(
                                    context,
                                    'Location sharing is not connected yet.',
                                  ),
                                  icon: const Icon(Icons.location_on),
                                  label: const Text('Share My Location'),
                                ),
                              ],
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
      ),
    );
  }
}
