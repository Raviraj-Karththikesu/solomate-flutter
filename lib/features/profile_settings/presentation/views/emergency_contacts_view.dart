import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../core/theme/solo_palette.dart';
import '../../../../core/theme/solo_tokens.dart';
import '../../../../shared/widgets/solo_feedback_widgets.dart';
import '../../domain/entities/profile_collections.dart';
import '../view_models/profile_collections_view_model.dart';
import '../../../../core/theme/solo_colors.dart';

final class EmergencyContactsView extends StatefulWidget {
  const EmergencyContactsView({
    super.key,
    required this.viewModel,
    this.allowMutations = true,
  });
  final ProfileCollectionsViewModel viewModel;
  final bool allowMutations;

  @override
  State<EmergencyContactsView> createState() => _EmergencyContactsViewState();
}

final class _EmergencyContactsViewState extends State<EmergencyContactsView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.viewModel.loadContacts();
    });
  }

  Future<void> _openEditor([EmergencyContact? contact]) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            _ContactEditor(viewModel: widget.viewModel, initial: contact),
      ),
    );
  }

  Future<void> _delete(EmergencyContact contact) async {
    final confirmed = await showSoloConfirmationDialog(
      context: context,
      title: 'Delete emergency contact?',
      message: 'Remove ${contact.name} from your emergency contacts?',
      confirmLabel: 'Delete',
    );
    if (!confirmed || !mounted) return;
    final success = await widget.viewModel.deleteContact(contact.contactId);
    if (!mounted || success) return;
    final message =
        widget.viewModel.mutationError?.userMessage ??
        'Could not delete contact.';
    SoloNotice.of(context)
        .show(NoticeMessage(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Emergency contacts')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) {
          final vm = widget.viewModel;
          if (vm.contactsStatus == CollectionStatus.idle ||
              vm.contactsStatus == CollectionStatus.loading) {
            return const SoloLoadingIndicator(
              message: 'Loading emergency contacts...',
            );
          }
          if (vm.contactsStatus == CollectionStatus.failed) {
            return SoloErrorState(
              failure: vm.contactsError!,
              onRetry: vm.loadContacts,
            );
          }
          return ListView(
            padding: const EdgeInsets.all(SoloSpacing.md),
            children: [
              Text(
                'Only your own emergency contacts are displayed.',
                style: TextStyle(color: SoloColors.textMuted),
              ),
              const SizedBox(height: SoloSpacing.md),
              if (widget.allowMutations) ...[
                SoloButton(
                  label: 'Add emergency contact',
                  onPressed: vm.busy ? null : () => _openEditor(),
                ),
                const SizedBox(height: SoloSpacing.md),
              ],
              if (vm.contacts.isEmpty)
                const SoloEmptyState(
                  title: 'No emergency contacts',
                  message: 'Add someone you trust so their contact is saved on your profile.',
                ),
              for (final contact in vm.contacts)
                Padding(
                  padding: const EdgeInsets.only(bottom: SoloSpacing.sm),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(SoloSpacing.sm),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ListTile(
                            leading: Icon(
                              Icons.contact_emergency_outlined,
                              color: SoloColors.brand,
                            ),
                            title: Text(contact.name),
                            subtitle: Text(
                              '${contact.phoneNumber} · ${contact.countryCode}',
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: vm.busy
                                    ? null
                                    : () => _openEditor(contact),
                                child: const AppText('Edit'),
                              ),
                              TextButton(
                                onPressed: vm.busy
                                    ? null
                                    : () => _delete(contact),
                                child: const AppText('Delete'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

final class _ContactEditor extends StatefulWidget {
  const _ContactEditor({required this.viewModel, this.initial});
  final ProfileCollectionsViewModel viewModel;
  final EmergencyContact? initial;

  @override
  State<_ContactEditor> createState() => _ContactEditorState();
}

final class _ContactEditorState extends State<_ContactEditor> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _country;
  String? _error;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initial?.name ?? '');
    _phone = TextEditingController(text: widget.initial?.phoneNumber ?? '');
    _country = TextEditingController(text: widget.initial?.countryCode ?? 'LK');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _country.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending) return;
    final draft = ContactDraft(
      name: _name.text,
      phoneNumber: _phone.text,
      countryCode: _country.text,
    );
    try {
      draft.toJson();
    } on FormatException {
      setState(
        () => _error =
            'Enter a name, valid phone number and two-letter country code.',
      );
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final success = widget.initial == null
        ? await widget.viewModel.createContact(draft)
        : await widget.viewModel.updateContact(
            widget.initial!.contactId,
            draft,
          );
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _sending = false;
      _error =
          widget.viewModel.mutationError?.userMessage ??
          'Unable to save contact.';
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.initial == null ? 'New contact' : 'Edit contact'),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(SoloSpacing.md),
        children: [
          TextField(
            controller: _name,
            maxLength: 120,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(label: AppText('Contact name')),
          ),
          const SizedBox(height: SoloSpacing.sm),
          TextField(
            controller: _phone,
            maxLength: 30,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              label: AppText('Phone number'),
              hintText: '+94771234567',
            ),
          ),
          const SizedBox(height: SoloSpacing.sm),
          TextField(
            controller: _country,
            maxLength: 2,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              label: AppText('Country code'),
              hintText: 'LK',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: SoloSpacing.md),
            Text(_error!, style: const TextStyle(color: SoloPalette.danger)),
          ],
          const SizedBox(height: SoloSpacing.lg),
          SoloButton(
            label: 'Save contact',
            onPressed: _sending ? null : _submit,
            isLoading: _sending,
          ),
        ],
      ),
    ),
  );
}
