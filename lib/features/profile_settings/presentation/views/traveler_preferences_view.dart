import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../core/theme/solo_tokens.dart';
import '../../../../shared/widgets/solo_feedback_widgets.dart';
import '../view_models/profile_settings_view_model.dart';

final class TravelerPreferencesView extends StatefulWidget {
  const TravelerPreferencesView({super.key, required this.viewModel});
  final ProfileSettingsViewModel viewModel;

  @override
  State<TravelerPreferencesView> createState() =>
      _TravelerPreferencesViewState();
}

final class _TravelerPreferencesViewState
    extends State<TravelerPreferencesView> {
  late final TextEditingController _language;
  String _theme = 'System';

  @override
  void initState() {
    super.initState();
    _language = TextEditingController(
      text: widget.viewModel.preferences?.preferredLanguageCode ?? 'en',
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await widget.viewModel.loadPreferences();
      if (!mounted) return;
      final p = widget.viewModel.preferences;
      if (p != null) {
        _language.text = p.preferredLanguageCode;
        setState(() {
          _theme = p.theme;
        });
      }
    });
  }

  @override
  void dispose() {
    _language.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Travel preferences')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(SoloSpacing.md),
          children: [
            TextField(
              controller: _language,
              maxLength: 10,
              decoration: const InputDecoration(
                label: AppText('Preferred language code'),
                hintText: 'en',
              ),
            ),
            const SizedBox(height: SoloSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _theme,
              decoration: const InputDecoration(label: AppText('Appearance')),
              items: const ['System', 'Light', 'Dark']
                  .map(
                    (value) =>
                        DropdownMenuItem(value: value, child: Text(value)),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _theme = value);
              },
            ),
            const SizedBox(height: SoloSpacing.md),
            const Text(
              'Appearance is stored on your account. Applying a global theme is controlled by the central app.',
            ),
            const SizedBox(height: SoloSpacing.lg),
            if (widget.viewModel.failure != null)
              Text(widget.viewModel.failure!.userMessage),
            const SizedBox(height: SoloSpacing.sm),
            SoloButton(
              label: 'Save preferences',
              isLoading: widget.viewModel.saving,
              onPressed: () async {
                final saved = await widget.viewModel.savePreferences(
                  _language.text.trim(),
                  _theme,
                );
                if (saved && context.mounted) Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    ),
  );
}
