import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/foundation.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../app/solo_services_scope.dart';
import '../../../../shared/widgets/profile_photo_avatar.dart';
import '../view_models/profile_settings_view_model.dart';

class ProfilePhotoEditor extends StatefulWidget {
  const ProfilePhotoEditor({super.key, required this.viewModel, required this.onBusy});
  final ProfileSettingsViewModel viewModel;
  final ValueChanged<bool> onBusy;
  @override
  State<ProfilePhotoEditor> createState() => _ProfilePhotoEditorState();
}

class _ProfilePhotoEditorState extends State<ProfilePhotoEditor> {
  bool _busy = false;
  String? _error;
  Future<void> _change(ImageSource? source) async {
    if (_busy || widget.viewModel.saving) return;
    final services = SoloServicesScope.of(context);
    final generation = services.session.generation;
    final owner = services.session.identity?.userId;
    if (owner == null) return;
    bool sameSession() => services.session.generation == generation &&
        services.session.identity?.userId == owner;
    final api = ProfilePhotoApi(services.protectedApi);
    setState(() { _busy = true; _error = null; });
    widget.onBusy(true);
    try {
      if (source == null) {
        final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
          title: const AppText('Remove profile photo?'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const AppText('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const AppText('Remove'))],
        ));
        if (confirm != true || !mounted || !sameSession()) return;
        await api.remove();
      } else {
        final file = await ImagePicker().pickImage(source: source, maxWidth: 768, maxHeight: 768, imageQuality: 80);
        if (file == null || !mounted) return;
        if (await file.length() > ProfilePhotoApi.maxBytes) throw const FormatException('Photo too large');
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
          title: const Text('Use this profile photo?'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Image.memory(bytes, width: 160, height: 160, fit: BoxFit.contain),
            const Text('Visible to travelers allowed to view your profile.'),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const AppText('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const AppText('Upload'))],
        ));
        if (confirm != true || !mounted || !sameSession()) return;
        await api.upload(bytes);
      }
      // Refresh the row version before any later profile details update.
      if (!mounted || !sameSession()) return;
      await widget.viewModel.load();
      if (mounted) SoloNotice.of(context).show(const NoticeMessage(kind: NoticeKind.success, content: AppText('Profile photo updated.')));
    } on FormatException {
      if (mounted) setState(() => _error = 'Choose a smaller JPEG, PNG or WebP photo (up to 512 KB).');
    } on Object {
      if (mounted) setState(() => _error = 'Unable to update photo. Check your connection and photo settings.');
    } finally {
      if (mounted) { setState(() => _busy = false); widget.onBusy(false); }
    }
  }
  @override
  Widget build(BuildContext context) => Column(children: [
    ProfilePhotoAvatar(own: true, revision: widget.viewModel.profile?.rowVersion, radius: 44,
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      child: const Icon(Icons.person_outline, size: 38)),
    if (_busy) const Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()) else
      Wrap(alignment: WrapAlignment.center, children: [
        TextButton.icon(onPressed: () => _change(ImageSource.gallery), icon: const Icon(Icons.photo_library_outlined), label: const AppText('Gallery')),
        if (!kIsWeb) TextButton.icon(onPressed: () => _change(ImageSource.camera), icon: const Icon(Icons.camera_alt_outlined), label: const AppText('Camera')),
        TextButton.icon(onPressed: () => _change(null), icon: const Icon(Icons.delete_outline), label: const AppText('Remove')),
      ]),
    if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
    const SizedBox(height: 12),
  ]);
}
