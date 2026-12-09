import 'package:flutter/material.dart';
import '../../../../shared/widgets/profile_photo_avatar.dart';

import '../../../../core/theme/theme_controller.dart';
import '../../../../shared/state/loadable.dart';
import '../../../connect_me/infrastructure/connect_me_api_repository.dart';
import '../../../connect_me/presentation/views/support_chat_screen.dart';
import '../../../help_me/domain/help_models.dart';
import '../../../help_me/infrastructure/help_me_api_repository.dart';
import '../../../home/application/saved_places_store.dart';
import '../../../permissions_notifications/infrastructure/notifications_api_repository.dart';
import '../../../trip_planning/infrastructure/trip_planning_api_repository.dart';
import '../../domain/entities/profile_details.dart';
import '../view_models/profile_collections_view_model.dart';
import '../view_models/profile_settings_view_model.dart';
import 'change_password_screen.dart';
import 'emergency_contacts_view.dart';
import 'profile_editor_view.dart';
import 'saved_places_view.dart';
import '../../../../core/theme/solo_colors.dart';

/// The Profile screen from the approved design. Every row is wired to a real
/// feature or says plainly that it is not available yet; nothing is faked.
final class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.viewModel,
    required this.collections,
    required this.saved,
    required this.theme,
    required this.help,
    required this.notifications,
    required this.trips,
    required this.connect,
    required this.changePassword,
    required this.onSignOut,
    required this.onOpenInterests,
    this.myUserId = '',
  });

  final ProfileSettingsViewModel viewModel;
  final ProfileCollectionsViewModel collections;
  final SavedPlacesStore saved;
  final ThemeController theme;
  final HelpMeApiRepository help;
  final NotificationsApiRepository notifications;
  final TripPlanningApiRepository trips;
  final ConnectMeApiRepository connect;
  final ChangePasswordRepository changePassword;
  final VoidCallback onSignOut;
  final VoidCallback onOpenInterests;

  /// The signed-in traveler, used by the support chat to tell own messages apart.
  final String myUserId;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

final class _ProfileScreenState extends State<ProfileScreen> {
  late final Loadable<int> _tripCount = Loadable(
    () async => (await widget.trips.trips()).length,
  );
  late final Loadable<int> _connectionCount = Loadable(
    () async => (await widget.connect.connections()).length,
  );
  late final Loadable<HelpingMode> _helping = Loadable(widget.help.helpingMode);
  late final Loadable<NotificationPreferences> _notify = Loadable(
    widget.notifications.preferences,
  );
  bool _helpingBusy = false;
  bool _notifyBusy = false;

  @override
  void initState() {
    super.initState();
    widget.viewModel.load();
    widget.viewModel.loadPreferences();
    widget.collections.loadContacts();
    widget.saved.load();
    _tripCount.load();
    _connectionCount.load();
    _helping.load();
    _notify.load();
  }

  @override
  void dispose() {
    _tripCount.dispose();
    _connectionCount.dispose();
    _helping.dispose();
    _notify.dispose();
    super.dispose();
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _info(String title, String body) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  Future<void> _setTheme(ThemeMode mode) async {
    final previous = widget.theme.mode;
    if (mode == previous) return;

    widget.theme.setMode(mode);
    final language =
        widget.viewModel.preferences?.preferredLanguageCode ?? 'en';
    final saved = await widget.viewModel.savePreferences(
      language,
      widget.theme.preferenceValue,
    );

    if (!saved && mounted) {
      widget.theme.setMode(previous);
      _say('Could not save your theme. Try again.');
    }
  }

  Future<void> _toggleHelping(bool enabled) async {
    final current = _helping.data;
    if (current == null || _helpingBusy) return;

    setState(() => _helpingBusy = true);
    try {
      _helping.replace(await widget.help.setHelpingMode(current, enabled));
    } on Object {
      if (mounted) {
        _say(
          current.hasActiveAssignment && !enabled
              ? 'Finish your active help assignment before turning this off.'
              : 'Could not change Helping Mode. Try again.',
        );
        await _helping.load();
      }
    }
    if (mounted) setState(() => _helpingBusy = false);
  }

  Future<void> _toggleNotifications(bool enabled) async {
    final current = _notify.data;
    if (current == null || _notifyBusy) return;

    setState(() => _notifyBusy = true);
    try {
      _notify.replace(
        await widget.notifications.savePreferences(
          current.copyWith(pushEnabled: enabled),
        ),
      );
    } on Object {
      if (mounted) {
        _say('Could not update notifications. Try again.');
        await _notify.load();
      }
    }
    if (mounted) setState(() => _notifyBusy = false);
  }

  Future<void> _confirmLogout() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again to use SoloMate.'),
        actions: [
          TextButton(
            key: const Key('logout_cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('logout_confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );

    if (yes == true) widget.onSignOut();
  }

  Future<void> _edit() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ProfileEditorView(viewModel: widget.viewModel),
    ),
  );

  Future<void> _contacts() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EmergencyContactsView(viewModel: widget.collections),
      ),
    );
    if (mounted) widget.collections.loadContacts();
  }

  /// A country flag from its ISO code, e.g. LK -> the Sri Lanka flag.
  static String _flag(String code) {
    if (code.length != 2) return '';
    const base = 0x1F1E6 - 0x41;

    return String.fromCharCodes(
      code.toUpperCase().codeUnits.map((unit) => base + unit),
    );
  }

  static const _countries = {
    'LK': 'Sri Lanka',
    'IN': 'India',
    'GB': 'United Kingdom',
    'US': 'United States',
    'AU': 'Australia',
    'CA': 'Canada',
    'DE': 'Germany',
    'FR': 'France',
    'JP': 'Japan',
    'SG': 'Singapore',
    'MY': 'Malaysia',
    'AE': 'United Arab Emirates',
    'NL': 'Netherlands',
    'NZ': 'New Zealand',
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        leading: const BackButton(key: Key('profile_back')),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.viewModel,
          builder: (context, _) {
            final profile = widget.viewModel.profile;

            if (widget.viewModel.status == ProfileScreenStatus.failed) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Your profile could not load.'),
                    TextButton(
                      key: const Key('profile_retry'),
                      onPressed: widget.viewModel.load,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              );
            }

            if (widget.viewModel.status == ProfileScreenStatus.missing) {
              return Center(
                child: FilledButton(
                  key: const Key('profile_create'),
                  onPressed: _edit,
                  child: const Text('Set up your profile'),
                ),
              );
            }

            if (profile == null) {
              return const Center(child: CircularProgressIndicator());
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _header(context, profile, scheme),
                const SizedBox(height: 16),
                _stats(context),
                const SizedBox(height: 12),
                _card([
                  ListTile(
                    key: const Key('profile_edit_options'),
                    leading: CircleAvatar(
                      backgroundColor: Color(0xFFC9EC74),
                      child: Icon(Icons.edit, color: SoloColors.brand),
                    ),
                    title: const Text(
                      'Profile Editing Options',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text('Update your name, bio and details'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _edit,
                  ),
                ]),
                const SizedBox(height: 12),
                _settings(context),
                const SizedBox(height: 12),
                _more(context, profile),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _card(List<Widget> children) => Card(
    margin: EdgeInsets.zero,
    child: Column(children: children),
  );

  Widget _header(BuildContext context, ProfileDetails profile, ColorScheme scheme) {
    final flag = _flag(profile.countryCode);
    final place = [
      if ((profile.city ?? '').isNotEmpty) profile.city!,
    ].join();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ProfilePhotoAvatar(
          own: true, revision: profile.rowVersion,
          radius: 42,
          backgroundColor: scheme.primaryContainer,
          child: Text(
            profile.displayName.isEmpty
                ? '?'
                : profile.displayName.substring(0, 1).toUpperCase(),
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: scheme.primary,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      profile.displayName,
                      key: const Key('profile_name'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (profile.isEmailVerified) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.verified, size: 18, color: Colors.blue),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              const Row(
                children: [
                  Icon(Icons.person_outline, size: 16),
                  SizedBox(width: 4),
                  Text('Solo Traveler'),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                [
                  if (flag.isNotEmpty) flag,
                  _countries[profile.countryCode] ?? profile.countryCode,
                  if (place.isNotEmpty) '·  $place',
                ].join(' '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        FilledButton.tonalIcon(
          key: const Key('profile_edit_button'),
          onPressed: _edit,
          icon: const Icon(Icons.edit, size: 16),
          label: const Text('Edit'),
        ),
      ],
    );
  }

  Widget _stat(
    BuildContext context, {
    required IconData icon,
    required String value,
    required String label,
    VoidCallback? onTap,
    Key? valueKey,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Icon(icon, size: 22),
              const SizedBox(height: 4),
              Text(
                value,
                key: valueKey,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              Text(label, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stats(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: ListenableBuilder(
        listenable: Listenable.merge([_tripCount, _connectionCount, widget.saved]),
        builder: (context, _) => Row(
          children: [
            _stat(
              context,
              icon: Icons.landscape_outlined,
              value: _tripCount.data?.toString() ?? '–',
              label: 'Trips',
              valueKey: const Key('stat_trips'),
            ),
            _stat(
              context,
              icon: Icons.groups_outlined,
              value: _connectionCount.data?.toString() ?? '–',
              label: 'Connections',
              valueKey: const Key('stat_connections'),
            ),
            _stat(
              context,
              icon: Icons.bookmark_border,
              value: widget.saved.isLoaded ? '${widget.saved.count}' : '–',
              label: 'Saved Places',
              valueKey: const Key('stat_saved'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SavedPlacesView(viewModel: widget.collections),
                ),
              ),
            ),
            _stat(
              context,
              icon: Icons.star_border,
              value: '–',
              label: 'Rating',
              valueKey: const Key('stat_rating'),
              onTap: () => _info(
                'No ratings yet',
                'A rating appears here once other travelers review you. '
                    'SoloMate never shows a rating that is not real.',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _settings(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.settings_outlined),
                SizedBox(width: 12),
                Text(
                  'Settings',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Row(
              children: [
                Icon(Icons.wb_sunny_outlined),
                SizedBox(width: 12),
                Text('Theme'),
              ],
            ),
            const SizedBox(height: 8),
            ListenableBuilder(
              listenable: widget.theme,
              builder: (context, _) => SizedBox(
                width: double.infinity,
                child: SegmentedButton<ThemeMode>(
                  key: const Key('theme_selector'),
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                  ),
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text('Light'),
                      icon: Icon(Icons.light_mode_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text('Dark'),
                      icon: Icon(Icons.dark_mode_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('Auto'),
                      icon: Icon(Icons.devices_outlined, size: 16),
                    ),
                  ],
                  selected: {widget.theme.mode},
                  onSelectionChanged: (set) => _setTheme(set.first),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row({
    required Key key,
    required IconData icon,
    required String title,
    String? value,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return ListTile(
      key: key,
      leading: Icon(icon),
      title: Text(title),
      trailing:
          trailing ??
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (value != null)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              const Icon(Icons.chevron_right),
            ],
          ),
      onTap: onTap,
    );
  }

  Widget _more(BuildContext context, ProfileDetails profile) {
    final flag = _flag(profile.countryCode);

    return Column(
      children: [
        _card([
          _row(
            key: const Key('row_terms'),
            icon: Icons.description_outlined,
            title: 'Terms & Conditions',
            onTap: () => _info(
              'Terms & Conditions',
              'The approved Terms & Conditions have not been published yet. '
                  'They will appear here once they are.',
            ),
          ),
          _row(
            key: const Key('row_language'),
            icon: Icons.language,
            title: 'App Language',
            value: 'English',
            onTap: () => _info(
              'App Language',
              'English is the only language available right now.',
            ),
          ),
          _row(
            key: const Key('row_logout'),
            icon: Icons.logout,
            title: 'Logout',
            onTap: _confirmLogout,
          ),
          ListenableBuilder(
            listenable: _helping,
            builder: (context, _) {
              final mode = _helping.data;

              return ListTile(
                key: const Key('row_helping_mode'),
                leading: const Icon(Icons.support),
                title: const Text('Helping Mode'),
                subtitle: _helping.failure != null && mode == null
                    ? const Text('Could not load')
                    : null,
                trailing: Switch(
                  key: const Key('switch_helping_mode'),
                  value: mode?.enabled ?? false,
                  onChanged: mode == null || _helpingBusy
                      ? null
                      : _toggleHelping,
                ),
              );
            },
          ),
        ]),
        const SizedBox(height: 12),
        _card([
          _row(
            key: const Key('row_location'),
            icon: Icons.location_on_outlined,
            title: 'Location',
            value: 'Device setting',
            onTap: () => _info(
              'Location',
              'SoloMate does not track your location in the background. '
                  'Location permission is managed in your device or browser '
                  'settings.',
            ),
          ),
          _row(
            key: const Key('row_country'),
            icon: Icons.flag_outlined,
            title: 'Country',
            value:
                '$flag ${_countries[profile.countryCode] ?? profile.countryCode}'
                    .trim(),
            onTap: _edit,
          ),
          ListenableBuilder(
            listenable: widget.collections,
            builder: (context, _) {
              final contacts = widget.collections.contacts;

              return _row(
                key: const Key('row_emergency'),
                icon: Icons.phone_outlined,
                title: 'Emergency Contact Number',
                value: contacts.isEmpty
                    ? 'Not set'
                    : contacts.first.phoneNumber,
                onTap: _contacts,
              );
            },
          ),
          _row(
            key: const Key('row_interests'),
            icon: Icons.interests_outlined,
            title: 'Travel Interests',
            onTap: widget.onOpenInterests,
          ),
          _row(
            key: const Key('row_support'),
            icon: Icons.headset_mic_outlined,
            title: 'Report and Support',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SupportChatScreen(
                  repository: widget.connect,
                  myUserId: widget.myUserId,
                ),
              ),
            ),
          ),
          _row(
            key: const Key('row_password'),
            icon: Icons.lock_outline,
            title: 'Change Password',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    ChangePasswordScreen(onChange: widget.changePassword.change),
              ),
            ),
          ),
          ListenableBuilder(
            listenable: _notify,
            builder: (context, _) {
              final prefs = _notify.data;

              return ListTile(
                key: const Key('row_notifications'),
                leading: const Icon(Icons.notifications_none),
                title: const Text('Notifications'),
                subtitle: _notify.failure != null && prefs == null
                    ? const Text('Could not load')
                    : null,
                trailing: Switch(
                  key: const Key('switch_notifications'),
                  value: prefs?.pushEnabled ?? false,
                  onChanged: prefs == null || _notifyBusy
                      ? null
                      : _toggleNotifications,
                ),
              );
            },
          ),
        ]),
      ],
    );
  }
}
