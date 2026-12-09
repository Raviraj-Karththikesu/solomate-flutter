import 'package:flutter/material.dart';

import '../view_models/help_me_home_view_model.dart';
import '../widgets/help_me_home_header.dart';
import 'emergency_service_details_screen.dart';
import '../../../../core/theme/solo_colors.dart';

class HelpMeHomeScreen extends StatefulWidget {
  const HelpMeHomeScreen({super.key, this.onPreviewSearch});

  final VoidCallback? onPreviewSearch;

  @override
  State<HelpMeHomeScreen> createState() => _HelpMeHomeScreenState();
}

class _HelpMeHomeScreenState extends State<HelpMeHomeScreen> {
  static Color get forest => SoloColors.brand;
  static Color get background => SoloColors.background;

  final _model = HelpMeHomeViewModel();

  static const _services = [
    ('Police', 'police.webp', Icons.local_police, Color(0xFF005BAA)),
    ('Ambulance', 'ambulance.webp', Icons.medical_services, Colors.red),
    (
      'Fire & Rescue',
      'fire_rescue.webp',
      Icons.local_fire_department,
      Colors.red,
    ),
    (
      'Disaster Help',
      'disaster_help.webp',
      Icons.thunderstorm,
      Colors.blueGrey,
    ),
    ('Tourism Hotline', 'tourism.webp', Icons.beach_access, Colors.teal),
    ('Expressway', 'expressway.webp', Icons.add_road, Colors.green),
    ('Women Helpline', 'women_helpline.webp', Icons.woman, Colors.pink),
    ('Child Helpline', 'child_helpline.webp', Icons.groups, Colors.purple),
  ];

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  void _unavailable() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('This feature is not connected yet.')),
    );
  }

  BoxDecoration _panel() {
    return BoxDecoration(
      color: SoloColors.surface,
      borderRadius: BorderRadius.circular(20),
      boxShadow: const [
        BoxShadow(
          color: Color(0x16073F2C),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: _model,
          builder: (context, child) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        HelpMeHomeHeader(
                          onMenu: _unavailable,
                          onNotifications: _unavailable,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _emergencyPanel(),
                              const SizedBox(height: 5),
                              _helpPanel(),
                              const SizedBox(height: 5),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                _navigation(),
              ],
            );
          },
        ),
      ),
    );
  }

  static const _numbers = [
    '119',
    '1990',
    '110',
    '117',
    '1912',
    '1969',
    '1938',
    '1929',
  ];

  static const _detailTitles = [
    'Police Emergency',
    'Ambulance Service',
    'Fire & Rescue Service',
    'Disaster Management',
    'Tourism Hotline',
    'Expressway Emergency',
    'Women Helpline',
    'Child Helpline',
  ];

  static const _descriptions = [
    'Police assistance for urgent safety and security incidents.',
    'Emergency medical assistance and ambulance service.',
    'Fire and rescue assistance.',
    'Assistance during natural disasters and related emergencies.',
    'Information and assistance for travelers in Sri Lanka.',
    'Emergency assistance for expressway users.',
    'Support and guidance for women needing assistance.',
    'Protection and assistance for children in need.',
  ];

  void _openEmergency(int index) {
    final service = _services[index];

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EmergencyServiceDetailsScreen(
          title: _detailTitles[index],
          image: service.$2,
          number: _numbers[index],
          icon: service.$3,
          description: _descriptions[index],
        ),
      ),
    );
  }

  Widget _emergencyPanel() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: _panel(),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.emergency, color: Colors.red, size: 25),
              SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Emergency Contacts (Sri Lanka)',
                  style: TextStyle(
                    color: forest,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          GridView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _services.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 5,
              mainAxisSpacing: 4,
              mainAxisExtent: 94,
            ),
            itemBuilder: (context, index) {
              final item = _services[index];
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openEmergency(index),
                child: _serviceCard(item.$1, item.$2, item.$3, item.$4, index),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _serviceCard(
    String title,
    String image,
    IconData icon,
    Color color,
    int index,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: index < 4 ? const Color(0xFFFFEEE5) : const Color(0xFFF1F6EF),
        borderRadius: BorderRadius.circular(11),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 5,
            offset: Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Expanded(
            child: Image.asset(
              'assets/help_me/emergency/$image',
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          SizedBox(
            height: 31,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 13, color: color),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: const TextStyle(
                        fontSize: 9,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 5),
            child: InkWell(
              onTap: () => _openEmergency(index),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                height: 22,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: index < 4
                      ? const Color(0xFFE91B24)
                      : const Color(0xFF008C48),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.call, size: 11, color: Colors.white),
                    const SizedBox(width: 3),
                    Text(
                      _numbers[index],
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _helpPanel() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: _panel(),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 94,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: FractionallySizedBox(
                      widthFactor: .58,
                      heightFactor: 1,
                      child: Image.asset(
                        'assets/help_me/illustrations/helping_hand.webp',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xFFFFFEF3),
                          Color(0xFFFFFEF3),
                          Color(0x00FFFFFF),
                        ],
                        stops: [0, .42, .80],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 9,
                    top: 8,
                    width: 155,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Need a Helping Hand?',
                          style: TextStyle(
                            color: forest,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Tell nearby SoloMate users what you need help with.',
                          style: TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          TextField(
            minLines: 1,
            maxLines: 3,
            maxLength: HelpMeHomeViewModel.maxDescriptionLength,
            onChanged: _model.updateDescription,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.edit_outlined, color: Colors.teal),
              hintText: 'Describe your situation...',
              hintStyle: const TextStyle(fontSize: 12),
              counterText: '',
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              errorText: _model.showErrors && !_model.hasValidDescription
                  ? 'Please describe your situation.'
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Material(
            color: Colors.transparent,
            child: SwitchListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 5),
              value: _model.shareLocation,
              activeThumbColor: Colors.white,
              activeTrackColor: const Color(0xFF08B725),
              onChanged: _model.updateShareLocation,
              secondary: Icon(
                Icons.location_on_outlined,
                color: forest,
                size: 26,
              ),
              title: const Text(
                'Use my current location',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
              subtitle: const Text(
                'Location not connected',
                style: TextStyle(fontSize: 10),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF00BFA5), Color(0xFF006B52)],
              ),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  final result = _model.submit();

                  if (result == HelpRequestSubmissionStatus.unavailable) {
                    final previewSearch = widget.onPreviewSearch;

                    if (previewSearch != null) {
                      previewSearch();
                    } else {
                      _unavailable();
                    }
                  }
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 72,
                      height: 46,
                      child: ClipRect(
                        child: Transform.scale(
                          scale: 1.65,
                          child: Image.asset(
                            'assets/help_me/illustrations/find_nearby_helper.png',
                            fit: BoxFit.contain,
                            alignment: Alignment.centerLeft,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 5),
                    SizedBox(
                      width: 1,
                      height: 25,
                      child: ColoredBox(color: Color(0xAAFFFFFF)),
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Find Nearby Helper',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(width: 9),
                    Icon(Icons.arrow_forward, color: Colors.white),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navigation() {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(8, 2, 8, 4),
        padding: const EdgeInsets.symmetric(vertical: 3),
        decoration: _panel(),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _navItem('Home', Icons.home_outlined),
            _navItem('Trips', Icons.luggage_outlined),
            _navItem('HelpMe', Icons.handshake_outlined, selected: true),
            _navItem('Connect', Icons.groups_outlined),
            _navItem('Profile', Icons.person_outline),
          ],
        ),
      ),
    );
  }

  Widget _navItem(String title, IconData icon, {bool selected = false}) {
    return InkWell(
      onTap: selected ? null : _unavailable,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: selected ? 40 : 30,
            height: 36,
            decoration: BoxDecoration(
              color: selected ? Colors.teal : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: selected ? Colors.white : Colors.blueGrey,
              size: 24,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: selected ? forest : Colors.blueGrey,
            ),
          ),
        ],
      ),
    );
  }
}
