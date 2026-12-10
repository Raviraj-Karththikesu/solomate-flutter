import 'dart:convert';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'pack_models.dart';
import 'pack_store.dart';
import 'pack_style.dart';

Future<DateTime?> pickPackTime(BuildContext c, DateTime current) async {
  final now = DateTime.now();
  final initial = current.isBefore(now) ? now : current;
  final date = await showDatePicker(
    context: c,
    initialDate: initial,
    firstDate: DateTime(now.year, now.month, now.day),
    lastDate: DateTime(initial.year + 5),
  );
  if (date == null || !c.mounted) return null;
  final time = await showTimePicker(
    context: c,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  return time == null
      ? null
      : DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

Future<void> editPackItem(
  BuildContext context,
  PackStore store, {
  bool multiple = false,
  PackItem? item,
}) => packSheet(
  context,
  (_) => _ItemForm(store: store, multiple: multiple, item: item),
);

class _ItemForm extends StatefulWidget {
  const _ItemForm({required this.store, required this.multiple, this.item});
  final PackStore store;
  final bool multiple;
  final PackItem? item;
  @override
  State<_ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<_ItemForm> {
  late final name = TextEditingController(text: widget.item?.name);
  late String? category = widget.item?.category, photo = widget.item?.photo;
  late int quantity = widget.item?.quantity ?? 1;
  late bool? priority = widget.item?.important;
  late bool multi = widget.multiple;
  final selected = <String>{};
  String? error;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void submit([String? suggestion]) {
    final item = widget.item;
    final names = suggestion != null
        ? [suggestion]
        : [...selected, if (name.text.trim().isNotEmpty) name.text.trim()];
    if (names.isEmpty) {
      setState(() => error = 'Enter a name or choose a common item.');
      return;
    }
    if (item == null) {
      widget.store.add(
        names,
        category: category,
        quantity: quantity,
        important: priority,
        photo: photo,
      );
    } else {
      item.name = names.first;
      item.category = category ?? item.category;
      item.quantity = quantity;
      item.important = priority ?? item.important;
      item.photo = photo;
      widget.store.save();
    }
    Navigator.pop(context);
  }

  Future<void> pickPhoto() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 420,
        maxHeight: 420,
        imageQuality: 72,
        requestFullMetadata: false,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 200000) {
        setState(() => error = 'Choose a smaller photo.');
        return;
      }
      setState(() {
        photo = base64Encode(bytes);
        error = null;
      });
    } on Object {
      if (mounted) setState(() => error = 'Could not open this photo.');
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      PackHeading(
        widget.item != null
            ? 'Edit item'
            : multi
            ? 'Common items'
            : 'Quick add item',
      ),
      TextField(
        controller: name,
        maxLength: 80,
        decoration: const InputDecoration(
          label: AppText('Item name'),
          counterText: '',
        ),
        onSubmitted: (_) => submit(),
      ),
      if (widget.item == null) ...[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const AppText('Select multiple'),
          value: multi,
          onChanged: (v) => setState(() {
            multi = v;
            selected.clear();
          }),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 3,
          children: [
            for (final s in commonItems.keys)
              FilterChip(
                label: Text(s),
                selected: selected.contains(s),
                onSelected: (v) {
                  if (!multi) {
                    submit(s);
                    return;
                  }
                  setState(() {
                    if (v) {
                      selected.add(s);
                    } else {
                      selected.remove(s);
                    }
                  });
                },
              ),
          ],
        ),
      ],
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const AppText('Optional details'),
        children: [
          DropdownButtonFormField<String>(
            initialValue: category,
            decoration: const InputDecoration(label: AppText('Category')),
            hint: const AppText('Automatic'),
            items: [
              for (final s in packCategories)
                DropdownMenuItem(value: s, child: Text(s)),
            ],
            onChanged: (v) => setState(() => category = v),
          ),
          Row(
            children: [
              const Expanded(child: AppText('Quantity')),
              IconButton(
                tooltip: 'Decrease quantity',
                onPressed: quantity > 1
                    ? () => setState(() => quantity--)
                    : null,
                icon: const Icon(Icons.remove),
              ),
              Text('$quantity'),
              IconButton(
                tooltip: 'Increase quantity',
                onPressed: () => setState(() => quantity++),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const AppText('High priority'),
            value:
                priority ?? (category ?? commonItems[name.text]) == 'Documents',
            onChanged: (v) => setState(() => priority = v),
          ),
          Row(
            children: [
              TextButton.icon(
                onPressed: pickPhoto,
                icon: const Icon(Icons.photo),
                label: Text(photo == null ? 'Add photo' : 'Change photo'),
              ),
              if (photo != null)
                TextButton(
                  onPressed: () => setState(() => photo = null),
                  child: const AppText('Remove photo'),
                ),
            ],
          ),
        ],
      ),
      if (error != null) Text(error!, style: const TextStyle(color: red)),
      FilledButton(
        onPressed: submit,
        child: Text(
          widget.item != null
              ? 'Save changes'
              : multi
              ? 'Add selected items'
              : 'Add item',
        ),
      ),
    ],
  );
}

Future<void> chooseStatus(
  BuildContext context,
  PackStore store,
  PackItem item,
) async {
  const labels = [
    'Inside my bag',
    'Carrying it personally',
    'Safely kept at my accommodation',
    'Temporarily given to someone',
    'Removed from my bag',
  ];
  final next = await packSheet<PackStatus>(
    context,
    (c) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PackHeading(item.name),
        for (final s in PackStatus.values.where((s) => s != PackStatus.left))
          ListTile(
            leading: PackBadge(statusIcon(s), statusColor(s)),
            title: Text(s.label),
            subtitle: Text(labels[s.index]),
            trailing: item.status == s ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(c, s),
          ),
      ],
    ),
  );
  if (next == null || !context.mounted) return;
  if (next == PackStatus.handover) {
    await packSheet(context, (_) => _Handover(store: store, item: item));
  } else {
    store.status(item, next);
  }
}

class _Handover extends StatefulWidget {
  const _Handover({required this.store, required this.item});
  final PackStore store;
  final PackItem item;
  @override
  State<_Handover> createState() => _HandoverState();
}

class _HandoverState extends State<_Handover> {
  late final holder = TextEditingController(
    text: widget.item.holder ?? 'Reception',
  );
  late DateTime? due = widget.item.due;
  final focus = FocusNode();
  @override
  void dispose() {
    holder.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PackHeading('Hand over ${widget.item.name}'),
      TextField(
        focusNode: focus,
        controller: holder,
        maxLength: 80,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          labelText: 'Given to',
          counterText: '',
        ),
      ),
      Wrap(
        spacing: 5,
        children: [
          for (final s in ['Reception', 'Laundry', 'Locker', 'Other'])
            ActionChip(
              label: Text(s),
              onPressed: () {
                setState(() => holder.text = s == 'Other' ? '' : s);
                if (s == 'Other') focus.requestFocus();
              },
            ),
        ],
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Expected collection'),
        subtitle: Text(due == null ? 'Before checkout' : stamp(context, due!)),
        trailing: const Icon(Icons.schedule),
        onTap: () async {
          final time = await pickPackTime(
            context,
            due ?? widget.store.trip!.checkout,
          );
          if (mounted && time != null) setState(() => due = time);
        },
      ),
      if (due != null)
        TextButton(
          onPressed: () => setState(() => due = null),
          child: const Text('Use checkout time'),
        ),
      FilledButton(
        onPressed: holder.text.trim().isEmpty
            ? null
            : () {
                widget.store.status(
                  widget.item,
                  PackStatus.handover,
                  holder: holder.text.trim(),
                  due: due,
                );
                Navigator.pop(context);
              },
        child: const Text('Confirm handover'),
      ),
    ],
  );
}

Future<void> receiveItem(
  BuildContext context,
  PackStore store,
  PackItem item,
) async {
  final next = await packSheet<PackStatus>(
    context,
    (c) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PackHeading('Received ${item.name}'),
        for (final s in [PackStatus.packed, PackStatus.withMe])
          ListTile(
            leading: PackBadge(statusIcon(s), statusColor(s)),
            title: Text(s.label),
            onTap: () => Navigator.pop(c, s),
          ),
      ],
    ),
  );
  if (next != null) store.status(item, next);
}

Future<bool> confirmItem(
  BuildContext c,
  String title,
  String message,
  String action,
) async =>
    await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const AppText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
