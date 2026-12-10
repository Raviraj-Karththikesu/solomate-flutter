import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../shared/widgets/api_image.dart';

import '../widgets/traveler_card.dart';
import '../../../../core/theme/solo_colors.dart';

class SendConnectionRequestScreen extends StatelessWidget {
  const SendConnectionRequestScreen({super.key, required this.traveler});

  final TravelerCardData traveler;

  @override
  Widget build(BuildContext context) {
    final forest = SoloColors.brand;
    final cream = SoloColors.background;

    final photo = traveler.photoUrl;

    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(
        title: const AppText('Connection Request'),
        backgroundColor: cream,
        foregroundColor: forest,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              CircleAvatar(
                radius: 52,
                backgroundColor: SoloColors.surfaceMuted,
                foregroundImage: photo == null || photo.isEmpty
                    ? null
                    : photo.startsWith('assets/')
                    ? AssetImage(photo) as ImageProvider
                    : apiImage(photo),
                child: Icon(
                  Icons.person_outline,
                  size: 50,
                  color: forest,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                traveler.name,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: forest,
                ),
              ),
              const SizedBox(height: 16),
              AppText(
                'Send a connection request?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: forest,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'You can start chatting after your '
                'connection request is accepted.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.black54,
                  height: 1.5,
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const AppText('Cancel'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => Navigator.of(context).pop(true),
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const AppText('Send Request'),
                  style: FilledButton.styleFrom(
                    backgroundColor: forest,
                    padding: const EdgeInsets.symmetric(vertical: 16),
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
