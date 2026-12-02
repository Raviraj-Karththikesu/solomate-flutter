import 'package:flutter/material.dart';

import '../../../core/theme/solo_theme.dart';
import 'views/explore_travelers_screen.dart';
import 'widgets/traveler_card.dart';

void main() {
  runApp(
    MaterialApp(
      title: 'Connect Me UI Preview',
      debugShowCheckedModeBanner: false,
      theme: SoloTheme.light,
      home: const ExploreTravelersScreen(
        previewTravelers: [
          TravelerCardData(
            name: 'Tharushi Silva',
            tripMatchPercentage: 92,
            biography: 'I love exploring hidden gems, hiking through mountains and capturing beautiful moments along the way.',
            tripLabel: 'Ella Trip - 14-16 Nov',
            rating: 4.8,
            reviewCount: 124,
            photoUrl: 'assets/images/connect_me/travelers/tharushi.png',
            subtitle: 'Sri Lanka | Solo Traveler',
            interests: ['Hiking', 'Photography', 'Mountains'],
            isVerified: true,
          ),
          TravelerCardData(
            name: 'Nimal Perera',
            tripMatchPercentage: 85,
            biography: 'I enjoy discovering Sri Lanka\'s cultural heritage, peaceful landscapes and beautiful natural destinations.',
            tripLabel: 'Kandy Trip - 20-22 Nov',
            rating: 4.7,
            reviewCount: 98,
            photoUrl: 'assets/images/connect_me/travelers/nimal.png',
            subtitle: 'Sri Lanka | Solo Traveler',
            interests: ['Culture', 'Photography', 'Nature'],
            isVerified: true,
          ),
          TravelerCardData(
            name: 'Aanya Roy',
            tripMatchPercentage: 78,
            biography: 'I love coastal adventures, local food and capturing unforgettable travel memories.',
            tripLabel: 'Galle Trip - 18-20 Nov',
            rating: 4.9,
            reviewCount: 210,
            photoUrl: 'assets/images/connect_me/travelers/aanya.png',
            subtitle: 'India | Solo Traveler',
            interests: ['Photography', 'Beach', 'Food'],
            isVerified: true,
          ),
          TravelerCardData(
            name: 'Rasath Ahmed',
            tripMatchPercentage: 88,
            biography: 'I enjoy cycling, exploring nature and discovering new places with fellow travelers.',
            tripLabel: 'Jaffna Trip - 21-24 Nov',
            rating: 4.6,
            reviewCount: 76,
            photoUrl: 'assets/images/connect_me/travelers/rasath.png',
            subtitle: 'Sri Lanka | Solo Traveler',
            interests: ['Cycling', 'Photography', 'Nature'],
            isVerified: true,
          ),
        ],
      ),
    ),
  );
}
