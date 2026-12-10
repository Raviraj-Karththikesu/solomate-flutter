import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/solo_tokens.dart';
import '../../../../shared/widgets/api_image.dart';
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
  ProfilePhotoUpload? _photo;
  String? _photoError;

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

  static const _maxPhotoBytes = 5 * 1024 * 1024;

  Future<void> _pickPhoto(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    final name = picked.name.isEmpty ? 'photo.jpg' : picked.name;
    final lower = name.toLowerCase();
    final type =
        picked.mimeType ??
        (lower.endsWith('.png')
            ? 'image/png'
            : lower.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg');
    if (!mounted) return;
    setState(() {
      if (bytes.length > _maxPhotoBytes) {
        _photoError = 'Choose a photo smaller than 5 MB.';
        return;
      }
      if (!const {'image/jpeg', 'image/png', 'image/webp'}.contains(type)) {
        _photoError = 'Use a JPEG, PNG or WebP photo.';
        return;
      }
      _photoError = null;
      _photo = ProfilePhotoUpload(
        bytes: bytes,
        fileName: name,
        contentType: type,
      );
    });
  }

  Future<void> _choosePhotoSource() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const AppText('Choose from gallery'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const AppText('Take a photo'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source != null) await _pickPhoto(source);
  }

  Widget _photoPicker(BuildContext context) {
    final photo = _photo;
    final avatar = photo != null
        ? CircleAvatar(radius: 48, backgroundImage: MemoryImage(photo.bytes))
        : SoloAvatar(
            name: _name.text,
            photoUrl: widget.viewModel.profile?.photoUrl,
            radius: 48,
          );

    return Column(
      children: [
        Center(
          child: Stack(
            children: [
              GestureDetector(
                key: const Key('profile_photo_picker'),
                onTap: _choosePhotoSource,
                child: avatar,
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Material(
                  color: Theme.of(context).colorScheme.primary,
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Change profile photo',
                    iconSize: 18,
                    color: Colors.white,
                    icon: const Icon(Icons.photo_camera),
                    onPressed: _choosePhotoSource,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: SoloSpacing.xs),
        Text(
          _photo != null
              ? 'New photo will be saved with your profile'
              : 'Add a profile photo (optional)',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (_photoError != null)
          Text(
            _photoError!,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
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
                _photoPicker(context),
                const SizedBox(height: SoloSpacing.md),
                TextFormField(
                  controller: _name,
                  maxLength: 120,
                  decoration: const InputDecoration(label: AppText('Display name')),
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
                    label: AppText('City (optional)'),
                  ),
                ),
                const SizedBox(height: SoloSpacing.sm),
                TextFormField(
                  controller: _bio,
                  maxLength: 500,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    label: AppText('About me (optional)'),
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
                      photo: _photo,
                    );
                    if (result && context.mounted) {
                      SoloNotice.of(context).show(
                        const NoticeMessage(kind: NoticeKind.success, content: AppText('Profile saved successfully.')),
                      );
                      Navigator.of(context).pop();
                    }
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
