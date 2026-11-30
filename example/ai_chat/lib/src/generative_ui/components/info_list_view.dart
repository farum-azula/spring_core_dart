import 'package:ai_chat/src/generative_ui/components/component_card.dart';
import 'package:ai_chat/src/generative_ui/components/info_list.dart';
import 'package:material_ui/material_ui.dart';

/// A titled list, one numbered row per item.
class InfoListView extends StatelessWidget {
  /// The view of [list].
  const InfoListView(this.list, {super.key});

  /// What the model wrote.
  final InfoList list;

  @override
  Widget build(BuildContext context) => ComponentCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(list.title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final (index, item) in list.items.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text('${index + 1}. $item'),
          ),
      ],
    ),
  );
}
