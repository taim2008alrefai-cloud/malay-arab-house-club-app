import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'theme.dart';

class Loading extends StatelessWidget {
  const Loading({super.key, this.text});
  final String? text;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircularProgressIndicator(),
            if (text != null) ...[const SizedBox(height: 16), Text(text!)],
          ]),
        ),
      );
}

/// Full-screen message with up to two buttons (pending approval, errors...).
class MessageScreen extends StatelessWidget {
  const MessageScreen({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String title, body, primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CircleAvatar(
              radius: 44,
              backgroundColor: AppColors.greenSoft,
              child: Icon(icon, size: 44, color: AppColors.green),
            ),
            const SizedBox(height: 24),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Text(body, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.grey, height: 1.6)),
            const SizedBox(height: 32),
            FilledButton(onPressed: onPrimary, child: Text(primaryLabel)),
            if (secondaryLabel != null) ...[
              const SizedBox(height: 10),
              OutlinedButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
            ],
          ]),
        ),
      ),
    );
  }
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color = AppColors.green, this.background = AppColors.greenSoft});
  final String text;
  final Color color, background;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final TaskStatus status;

  @override
  Widget build(BuildContext context) => Tag(status.label, color: status.color, background: status.background);
}

class TaskCard extends StatelessWidget {
  const TaskCard({super.key, required this.task, required this.dir, required this.onTap, this.showAssignee = false});
  final ClubTask task;
  final Dir dir;
  final VoidCallback onTap;
  final bool showAssignee;

  @override
  Widget build(BuildContext context) {
    final event = dir.event(task.eventId);
    final doneItems = task.checklist.where((c) => c.done).length;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(task.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              Tag(event == null ? task.category : '${task.category}: $event'),
              if (task.isUrgent) const Tag('مهم جداً', color: AppColors.red, background: AppColors.redSoft),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Icon(Icons.schedule, size: 16, color: task.isOverdue ? AppColors.red : AppColors.grey),
              const SizedBox(width: 4),
              Text(
                task.isOverdue ? 'متأخرة • ${formatDue(task.dueDate)}' : formatDue(task.dueDate),
                style: TextStyle(fontSize: 13, color: task.isOverdue ? AppColors.red : AppColors.grey),
              ),
              const Spacer(),
              StatusChip(task.status),
            ]),
            if (showAssignee) ...[
              const SizedBox(height: 6),
              Row(children: [
                const Icon(Icons.person_outline, size: 16, color: AppColors.grey),
                const SizedBox(width: 4),
                Text(dir.pos(task.assignedTo), style: const TextStyle(fontSize: 13, color: AppColors.grey)),
              ]),
            ],
            if (task.checklist.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: LinearProgressIndicator(
                    value: doneItems / task.checklist.length,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(6),
                    backgroundColor: AppColors.greySoft,
                  ),
                ),
                const SizedBox(width: 8),
                Text('$doneItems/${task.checklist.length}', style: const TextStyle(fontSize: 12, color: AppColors.grey)),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}

void showSnack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
