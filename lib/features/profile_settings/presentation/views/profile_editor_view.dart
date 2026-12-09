import 'package:flutter/material.dart';

import '../../../../core/theme/solo_tokens.dart';
import '../../../../shared/widgets/solo_feedback_widgets.dart';
import '../../domain/entities/profile_details.dart';
import '../view_models/profile_settings_view_model.dart';
import '../widgets/profile_photo_editor.dart';
import '../../../../app/solo_services_scope.dart';

final class ProfileEditorView extends StatefulWidget {
  const ProfileEditorView({super.key, required this.viewModel});
  final ProfileSettingsViewModel viewModel;

  @override
  State<ProfileEditorView> createState() => _ProfileEditorViewState();
}

final class _ProfileEditorViewState extends State<ProfileEditorView> {
  final _formKey = GlobalKey<FormState>();
  bool _photoBusy = false;
  late final TextEditingController _name;
  late final TextEditingController _country;
  late final TextEditingController _city;
  late final TextEditingController _bio;

  @override
  void initState() {
    super.initState();
    final p = widget.viewModel.profile;
    _name = TextEditingController(text: p?.displayName ?? '');
    _country = TextEditingController(text: p?.countryCode ?? 'LK');
    _city = TextEditingController(text: p?.city ?? '');
    _bio = TextEditingController(text: p?.bio ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _country.dispose();
    _city.dispose();
    _bio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.viewModel.profile == null ? 'Create profile' : 'Edit profile',
      ),
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) => SingleChildScrollView(
          padding: const EdgeInsets.all(SoloSpacing.md),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.viewModel.profile != null &&
                    context.dependOnInheritedWidgetOfExactType<SoloServicesScope>() != null)
                  ProfilePhotoEditor(viewModel: widget.viewModel,
                    onBusy: (busy) { if (mounted) setState(() => _photoBusy = busy); }),
                TextFormField(
                  controller: _name,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'Display name'),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? 'Display name is required'
                      : null,
                ),
                const SizedBox(height: SoloSpacing.sm),
                TextFormField(
                  controller: _country,
                  maxLength: 2,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Country code (e.g. LK)',
                  ),
                  validator: (value) =>
                      RegExp(r'^[A-Z]{2}$').hasMatch(value?.trim() ?? '')
                      ? null
                      : 'Use two uppercase letters',
                ),
                const SizedBox(height: SoloSpacing.sm),
                TextFormField(
                  controller: _city,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'City (optional)',
                  ),
                ),
                const SizedBox(height: SoloSpacing.sm),
                TextFormField(
                  controller: _bio,
                  maxLength: 500,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'About me (optional)',
                  ),
                ),
                const SizedBox(height: SoloSpacing.md),
                if (widget.viewModel.failure != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: SoloSpacing.md),
                    child: Text(widget.viewModel.failure!.userMessage),
                  ),
                SoloButton(
                  label: widget.viewModel.profile == null
                      ? 'Create profile'
                      : 'Save changes',
                  isLoading: widget.viewModel.saving || _photoBusy,
                  onPressed: () async {
                    if (_photoBusy) return;
                    if (!(_formKey.currentState?.validate() ?? false)) return;
                    final result = await widget.viewModel.save(
                      ProfileDraft(
                        displayName: _name.text,
                        countryCode: _country.text,
                        city: _city.text,
                        bio: _bio.text,
                      ),
                    );
                    if (result && context.mounted) Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
