import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';

import '../../../../shared/widgets/profile_photo_avatar.dart';

import '../../../../shared/widgets/api_image.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../../core/localization/app_language.dart';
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
enum ProfileScreenSection { profile, settings, safety, support }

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
    this.section = ProfileScreenSection.profile,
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
  final ProfileScreenSection section;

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
  late final Loadable<HelperRating?> _rating = Loadable(widget.help.ratingSummary);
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
    _rating.load();
    _helping.load();
    _notify.load();
  }

  @override
  void dispose() {
    _tripCount.dispose();
    _connectionCount.dispose();
    _rating.dispose();
    _helping.dispose();
    _notify.dispose();
    super.dispose();
  }

  String _tr(String text) => appText(context, text);

  void _say(String text) => SoloNotice.of(context)
    ..hide()
    ..show(NoticeMessage(kind: NoticeKind.error, content: Text(_tr(text))));

  Future<void> _info(String title, String body) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(_tr(title)),
      content: Text(_tr(body)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(_tr("OK")),
        ),
      ],
    ),
  );

  Future<void> _chooseLanguage() async {
    if (widget.viewModel.saving) return;
    final controller = AppLanguageScope.maybeOf(context);
    final selected = AppLanguageController.normalize(
      controller?.value.languageCode ??
          widget.viewModel.preferences?.preferredLanguageCode,
    );
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(_tr('Choose your language')),
        children: [
          for (final entry in AppLanguageController.names.entries)
            ListTile(
              key: Key('language_${entry.key}'),
              leading: Icon(
                entry.key == selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
              ),
              title: Text(entry.value),
              onTap: () => Navigator.of(dialogContext).pop(entry.key),
            ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(_tr('Cancel')),
          ),
        ],
      ),
    );
    if (!mounted ||
        choice == null ||
        choice == selected ||
        widget.viewModel.saving)
      return;
    if (widget.viewModel.preferences == null)
      await widget.viewModel.loadPreferences();
    if (!mounted) return;
    final preferences = widget.viewModel.preferences;
    if (preferences == null ||
        !await widget.viewModel.savePreferences(choice, preferences.theme)) {
      if (mounted) _say('Could not save your language. Try again.');
      return;
    }
    if (!mounted) return;
    controller?.select(choice);
    setState(() {});
  }

  Future<void> _setTheme(ThemeMode mode) async {
    if (widget.viewModel.saving) return;
    final previous = widget.theme.mode;
    if (mode == previous) return;

    widget.theme.setMode(mode);
    final language =
        AppLanguageScope.maybeOf(context)?.value.languageCode ??
        AppLanguageController.normalize(
          widget.viewModel.preferences?.preferredLanguageCode,
        );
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

  Future<void> _toggleNotifications(
    bool enabled, {
    String category = 'master',
  }) async {
    final current = _notify.data;
    if (current == null || _notifyBusy) return;

    setState(() => _notifyBusy = true);
    try {
      _notify.replace(
        await widget.notifications.savePreferences(switch (category) {
          'help' => current.copyWith(helpMePush: enabled),
          'connect' => current.copyWith(connectMePush: enabled),
          'chat' => current.copyWith(chatPush: enabled),
          _ => current.copyWith(pushEnabled: enabled),
        }),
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
        title: Text(_tr("Log out?")),
        content: Text(_tr("You will need to sign in again to use SoloMate.")),
        actions: [
          TextButton(
            key: const Key('logout_cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_tr("Cancel")),
          ),
          FilledButton(
            key: const Key('logout_confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(_tr("Log out")),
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
        title: Text(_tr(switch (widget.section) {
          ProfileScreenSection.profile => 'Profile',
          ProfileScreenSection.settings => 'Settings',
          ProfileScreenSection.safety => 'Safety',
          ProfileScreenSection.support => 'Help & support',
        })),
        leading: const BackButton(key: Key('profile_back')),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.viewModel,
          builder: (context, _) {
            final profile = widget.viewModel.profile;
            if (widget.section != ProfileScreenSection.profile) {
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  if (widget.section == ProfileScreenSection.settings) ...[
                    _settings(context),
                    const SizedBox(height: 12),
                  ],
                  _more(context, profile),
                ],
              );
            }

            if (widget.viewModel.status == ProfileScreenStatus.failed) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_tr("Your profile could not load.")),
                    TextButton(
                      key: const Key('profile_retry'),
                      onPressed: widget.viewModel.load,
                      child: Text(_tr("Retry")),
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
                  child: Text(_tr("Set up your profile")),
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
                    title: Text(
                      _tr("Profile Editing Options"),
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(_tr("Update your name, bio and details")),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _edit,
                  ),
                ]),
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

  Widget _header(
    BuildContext context,
    ProfileDetails profile,
    ColorScheme scheme,
  ) {
    final flag = _flag(profile.countryCode);
    final place = [if ((profile.city ?? '').isNotEmpty) profile.city!].join();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SoloAvatar(
          key: const Key('profile_avatar'),
          name: profile.displayName,
          photoUrl: profile.photoUrl,
          radius: 42,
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
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 16),
                  SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      _tr("Solo Traveler"),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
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
        if (MediaQuery.sizeOf(context).width < 480)
          IconButton.filledTonal(
            key: const Key('profile_edit_button'),
            tooltip: _tr("Edit"),
            onPressed: _edit,
            icon: const Icon(Icons.edit),
          )
        else
          FilledButton.tonalIcon(
            key: const Key('profile_edit_button'),
            onPressed: _edit,
            icon: const Icon(Icons.edit, size: 16),
            label: Text(_tr("Edit")),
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
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(
            children: [
              Icon(icon, size: 22),
              const SizedBox(height: 4),
              Text(
                value,
                key: valueKey,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                _tr(label),
                style: const TextStyle(fontSize: 12),
                textAlign: TextAlign.center,
              ),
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
        listenable: Listenable.merge([
          _tripCount,
          _connectionCount,
          _rating,
          widget.saved,
        ]),
        builder: (context, _) {
          final stats = <Widget>[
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
                  builder: (_) =>
                      SavedPlacesView(viewModel: widget.collections),
                ),
              ),
            ),
            _stat(
              context,
              icon: _rating.data?.hasRating == true ? Icons.star : Icons.star_border,
              value: _rating.data?.label ?? '–',
              label: 'Rating',
              valueKey: const Key('stat_rating'),
              onTap: () {
                final rating = _rating.data;
                if (rating != null && rating.hasRating) {
                  final n = rating.ratingCount;
                  _info(
                    'Your rating: ${rating.label} / 5',
                    'Average of $n rating${n == 1 ? '' : 's'} from travelers you helped '
                        'through Help Me.',
                  );
                } else {
                  _info(
                    'No ratings yet',
                    'A rating appears here once a traveler you help through Help Me '
                        'rates you. SoloMate never shows a rating that is not real.',
                  );
                }
              },
            ),
          ];
          return LayoutBuilder(
            builder: (context, constraints) {
              final compact =
                  constraints.maxWidth < 460 &&
                  Localizations.localeOf(context).languageCode != 'en';
              if (!compact && constraints.maxWidth >= 280) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: stats,
                );
              }
              return Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: stats.take(2).toList(),
                  ),
                  const Divider(height: 1),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: stats.skip(2).toList(),
                  ),
                ],
              );
            },
          );
        },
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
            Row(
              children: [
                const Icon(Icons.settings_outlined),
                SizedBox(width: 12),
                Text(
                  _tr("Settings"),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.wb_sunny_outlined),
                SizedBox(width: 12),
                Text(_tr("Theme")),
              ],
            ),
            const SizedBox(height: 8),
            ListenableBuilder(
              listenable: widget.theme,
              builder: (context, _) => Wrap(
                key: const Key('theme_selector'),
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final option in const [
                    (ThemeMode.light, Icons.light_mode_outlined, 'Light'),
                    (ThemeMode.dark, Icons.dark_mode_outlined, 'Dark'),
                    (ThemeMode.system, Icons.devices_outlined, 'Auto'),
                  ])
                    ChoiceChip(
                      avatar: Icon(option.$2, size: 16),
                      label: Text(_tr(option.$3)),
                      selected: widget.theme.mode == option.$1,
                      onSelected: (selected) {
                        if (selected) _setTheme(option.$1);
                      },
                    ),
                ],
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
      title: Text(_tr(title)),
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

  Widget _more(BuildContext context, ProfileDetails? profile) {
    final countryCode = profile?.countryCode ?? '';
    final flag = _flag(countryCode);
    return _sectionCard([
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
            value:
                AppLanguageController.names[AppLanguageController.normalize(
                  AppLanguageScope.maybeOf(context)?.value.languageCode ??
                      widget.viewModel.preferences?.preferredLanguageCode,
                )]!,
            onTap: widget.viewModel.saving ? null : _chooseLanguage,
          ),
          _row(
            key: const Key('row_logout'),
            icon: Icons.logout,
            title: 'Logout',
            onTap: _confirmLogout,
          ),
          ListenableBuilder(
            key: const Key('row_helping_group'),
            listenable: _helping,
            builder: (context, _) {
              final mode = _helping.data;

              return ListTile(
                key: const Key('row_helping_mode'),
                leading: const Icon(Icons.support),
                title: Text(_tr("Helping Mode")),
                subtitle: _helping.failure != null && mode == null
                    ? Text(_tr("Could not load"))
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
        
          _row(
            key: const Key('row_location'),
            icon: Icons.location_on_outlined,
            title: 'Location',
            value: _tr('Device setting'),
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
                '$flag ${_countries[countryCode] ?? countryCode}'
                    .trim(),
            onTap: _edit,
          ),
          ListenableBuilder(
            key: const Key('row_emergency_group'),
            listenable: widget.collections,
            builder: (context, _) {
              final contacts = widget.collections.contacts;

              return _row(
                key: const Key('row_emergency'),
                icon: Icons.phone_outlined,
                title: 'Emergency Contact Number',
                value: contacts.isEmpty
                    ? _tr('Not set')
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
                builder: (_) => ChangePasswordScreen(
                  onChange: widget.changePassword.change,
                ),
              ),
            ),
          ),
          ListenableBuilder(
            key: const Key('row_notification_group'),
            listenable: _notify,
            builder: (context, _) {
              final prefs = _notify.data;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    key: const Key('row_notifications'),
                    leading: const Icon(Icons.notifications_none),
                    title: Text(_tr("Notifications")),
                    subtitle: _notify.failure != null && prefs == null
                        ? Text(_tr("Could not load"))
                        : null,
                    trailing: Switch(
                      key: const Key('switch_notifications'),
                      value: prefs?.pushEnabled ?? false,
                      onChanged: prefs == null || _notifyBusy
                          ? null
                          : _toggleNotifications,
                    ),
                  ),
                  SwitchListTile(
                    key: const Key('switch_help_me_notifications'),
                    secondary: const Icon(Icons.volunteer_activism_outlined),
                    title: Text(_tr('HelpMe notifications')),
                    value: prefs?.helpMePush ?? false,
                    onChanged:
                        prefs == null || !prefs.pushEnabled || _notifyBusy
                        ? null
                        : (enabled) =>
                              _toggleNotifications(enabled, category: 'help'),
                  ),
                  SwitchListTile(
                    key: const Key('switch_connect_me_notifications'),
                    secondary: const Icon(Icons.people_outline),
                    title: Text(_tr('ConnectMe notifications')),
                    value: prefs?.connectMePush ?? false,
                    onChanged:
                        prefs == null || !prefs.pushEnabled || _notifyBusy
                        ? null
                        : (enabled) => _toggleNotifications(
                            enabled,
                            category: 'connect',
                          ),
                  ),
                  SwitchListTile(
                    key: const Key('switch_chat_notifications'),
                    secondary: const Icon(Icons.chat_bubble_outline),
                    title: Text(_tr('Chat notifications')),
                    value: prefs?.chatPush ?? false,
                    onChanged:
                        prefs == null || !prefs.pushEnabled || _notifyBusy
                        ? null
                        : (enabled) =>
                              _toggleNotifications(enabled, category: 'chat'),
                  ),
                ],
              );
            },
          ),
            ]);
  }

  // Keep a single owner for each preference and preserve its existing API action.
  Widget _sectionCard(List<Widget> rows) {
    final keys = switch (widget.section) {
      ProfileScreenSection.profile => const {'row_country', 'row_interests'},
      ProfileScreenSection.settings => const {'row_language', 'row_password', 'row_notification_group', 'row_logout'},
      ProfileScreenSection.safety => const {'row_helping_group', 'row_location', 'row_emergency_group'},
      ProfileScreenSection.support => const {'row_support', 'row_terms'},
    };
    final byKey = <String, Widget>{
      for (final row in rows)
        if (row.key is ValueKey<String>) (row.key as ValueKey<String>).value: row,
    };
    return _card([for (final key in keys) if (byKey.containsKey(key)) byKey[key]!]);
  }
}
