import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'item_sheets.dart';
import 'pack_models.dart';
import 'pack_store.dart';
import 'pack_style.dart';

class PackItems extends StatefulWidget {
  const PackItems(this.store, {super.key});
  final PackStore store;
  @override
  State<PackItems> createState() => _PackItemsState();
}

class _PackItemsState extends State<PackItems> {
  String query = '';
  PackStatus? filter;
  Future<void> details(PackItem i) async {
    final action = await packSheet<String>(
      context,
      (c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ItemBadge(i),
              const SizedBox(width: 12),
              Expanded(child: PackHeading(i.name)),
            ],
          ),
          Text(
            '${i.category} · Quantity ${i.quantity}${i.important ? ' · High priority' : ''}',
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(statusIcon(i.status), color: statusColor(i.status)),
            title: Text(i.status.label),
            subtitle: Text('${i.location} · ${stamp(c, i.updated)}'),
          ),
          if (i.holder != null)
            Text(
              'With ${i.holder} · Collect by ${stamp(c, i.due ?? widget.store.trip!.checkout)}',
            ),
          if (i.status == PackStatus.handover)
            FilledButton(
              onPressed: () => Navigator.pop(c, 'receive'),
              child: const Text('Mark as received'),
            ),
          OutlinedButton(
            onPressed: () => Navigator.pop(c, 'status'),
            child: const AppText('Change status'),
          ),
          Wrap(
            children: [
              TextButton(
                onPressed: () => Navigator.pop(c, 'edit'),
                child: const AppText('Edit item'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(c, 'delete'),
                child: const AppText('Delete item'),
              ),
            ],
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'receive':
        await receiveItem(context, widget.store, i);
      case 'status':
        await chooseStatus(context, widget.store, i);
      case 'edit':
        await editPackItem(context, widget.store, item: i);
      case 'delete':
        if (await confirmItem(
          context,
          'Delete ${i.name}?',
          'Remove this item from your packing list?',
          'Delete',
        )) {
          widget.store.trip!.items.remove(i);
          widget.store.save();
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.store.trip!;
    final items = t.items
        .where(
          (i) =>
              (filter == null || i.status == filter) &&
              i.name.toLowerCase().contains(query.trim().toLowerCase()),
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${t.items.length} belongings',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            FilledButton.icon(
              onPressed: () => editPackItem(context, widget.store),
              icon: const Icon(Icons.add),
              label: const AppText('Quick Add'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          onChanged: (v) => setState(() => query = v),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hint: AppText('Search items'),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          children: [
            for (final s in <PackStatus?>[
              null,
              ...PackStatus.values.where((s) => s != PackStatus.left),
            ])
              ChoiceChip(
                showCheckmark: false,
                label: Text(s?.label ?? 'All'),
                selected: filter == s,
                onSelected: (_) => setState(() => filter = s),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          PackBox(
            Text(
              t.items.isEmpty
                  ? 'Your checklist is empty. Add your first item.'
                  : 'No matching items.',
            ),
          ),
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PackBox(
              Row(
                children: [
                  ItemBadge(i),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () => details(i),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            i.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            t.warning(i)
                                ? '${i.status.label} · Needs attention'
                                : i.status.label,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: t.warning(i)
                                  ? const Color(0xffaa2229)
                                  : Color.alphaBlend(
                                      Colors.black26,
                                      statusColor(i.status),
                                    ),
                            ),
                          ),
                          Text(
                            i.holder ?? i.location,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Checkbox(
                    semanticLabel: 'Pack ${i.name}',
                    value: i.status == PackStatus.packed,
                    onChanged: (v) {
                      widget.store.status(
                        i,
                        v == true ? PackStatus.packed : PackStatus.inUse,
                      );
                      if (v != true) chooseStatus(context, widget.store, i);
                    },
                  ),
                  IconButton(
                    tooltip: 'Details for ${i.name}',
                    onPressed: () => details(i),
                    icon: const Icon(Icons.more_vert),
                  ),
                ],
              ),
              padding: 10,
            ),
          ),
      ],
    );
  }
}
