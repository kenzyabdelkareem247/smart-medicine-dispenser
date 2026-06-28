// lib/screens/schedule_tab.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../config.dart';
import '../models/models.dart';
import '../services/firebase_service.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

class ScheduleTab extends StatelessWidget {
  final List<DoseSlot> schedule;
  final UserRole role;
  final FirebaseService svc;
  final VoidCallback onChanged;

  const ScheduleTab({
    super.key,
    required this.schedule,
    required this.role,
    required this.svc,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionHeader(
          title: '📅 DOSE SCHEDULE',
          trailing: Text('${schedule.length}/day',
              style: GoogleFonts.dmMono(
                  fontSize: 11, color: p.muted)),
        ),

        if (schedule.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: Center(
              child: Text('No doses scheduled yet.',
                  style: GoogleFonts.dmMono(
                      color: p.muted, fontSize: 13)),
            ),
          )
        else
          ...schedule.asMap().entries.map((entry) => _SlotCard(
                slot: entry.value,
                role: role,
                onEdit: (k, t, l, p) => _showEditSheet(context, k, t, l, p),
                onDelete: (k) => _confirmDelete(context, k),
              ).animate(delay: (entry.key * 60).ms).fadeIn().slideX(begin: 0.05)),

        if (role.canWrite) ...[
          const SizedBox(height: 16),
          ScaleTap(
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _showAddSheet(context),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Dose'),
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _showAddSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      isScrollControlled: true,
      builder: (_) => _DoseForm(
        title: 'Add Dose',
        onSave: (time, label, priority) async {
          await svc.addDose(time, label, priority);
          onChanged();
        },
      ),
    );
  }

  void _showEditSheet(
      BuildContext context, String key, String time, String label, DosePriority priority) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      isScrollControlled: true,
      builder: (_) => _DoseForm(
        title: 'Edit Dose',
        initialTime: time,
        initialLabel: label,
        initialPriority: priority,
        onSave: (t, l, p) async {
          await svc.updateDose(key, t, l, p);
          onChanged();
        },
      ),
    );
  }

  void _confirmDelete(BuildContext context, String key) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: context.palette.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: context.palette.border)),
        title: Text('Delete Dose',
            style: GoogleFonts.syne(
                color: context.palette.text, fontWeight: FontWeight.w800)),
        content: Text('Remove this dose from the schedule?',
            style: GoogleFonts.dmMono(
                color: context.palette.muted, fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel',
                style: GoogleFonts.dmMono(color: context.palette.muted)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await svc.deleteDose(key);
              onChanged();
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _SlotCard extends StatelessWidget {
  final DoseSlot slot;
  final UserRole role;
  final void Function(String, String, String, DosePriority) onEdit;
  final void Function(String) onDelete;

  const _SlotCard({
    required this.slot,
    required this.role,
    required this.onEdit,
    required this.onDelete,
  });

  Color _badgeColor(DosePriority p) => switch (p) {
    DosePriority.high   => AppColors.red,
    DosePriority.medium => Colors.amber,
    DosePriority.low    => const Color(0xFF5A6178),
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final badgeColor = _badgeColor(slot.priority);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      child: Row(children: [
        Text(slot.time12h,
            style: GoogleFonts.dmMono(
                fontSize: 16, color: AppColors.green,
                fontWeight: FontWeight.w500)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(slot.label,
                  style: GoogleFonts.spaceGrotesk(
                      fontSize: 14, color: p.text)),
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
                ),
                child: Text(slot.priority.label,
                    style: GoogleFonts.dmMono(
                        fontSize: 10, color: badgeColor,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
        if (role.canWrite) ...[
          IconButton(
            icon: const Icon(Icons.edit_outlined,
                color: AppColors.blue, size: 18),
            onPressed: () => onEdit(slot.key, slot.time, slot.label, slot.priority),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline,
                color: AppColors.red, size: 18),
            onPressed: () => onDelete(slot.key),
          ),
        ],
      ]),
    );
  }
}

class _DoseForm extends StatefulWidget {
  final String title;
  final String? initialTime;
  final String? initialLabel;
  final DosePriority? initialPriority;
  final Future<void> Function(String time, String label, DosePriority priority) onSave;

  const _DoseForm({
    required this.title,
    this.initialTime,
    this.initialLabel,
    this.initialPriority,
    required this.onSave,
  });

  @override
  State<_DoseForm> createState() => _DoseFormState();
}

class _DoseFormState extends State<_DoseForm> {
  late TimeOfDay _time;
  late TextEditingController _labelCtrl;
  late DosePriority _priority;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialTime != null) {
      final parts = widget.initialTime!.split(':');
      _time = TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    } else {
      _time = TimeOfDay.now();
    }
    _labelCtrl = TextEditingController(text: widget.initialLabel ?? '');
    _priority = widget.initialPriority ?? DosePriority.medium;
  }

  @override
  void dispose() { _labelCtrl.dispose(); super.dispose(); }

  Future<void> _pickTime() async {
    final p = context.palette;
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          timePickerTheme: TimePickerThemeData(
            backgroundColor: p.surface,
            hourMinuteColor: p.surface2,
            dialBackgroundColor: p.surface2,
            dialHandColor: AppColors.green,
            entryModeIconColor: AppColors.green,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _time = picked);
  }

  String get _timeStr {
    final h = _time.hour.toString().padLeft(2, '0');
    final m = _time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String get _time12 {
    final h12 = _time.hourOfPeriod == 0 ? 12 : _time.hourOfPeriod;
    final m = _time.minute.toString().padLeft(2, '0');
    final p = _time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h12:$m $p';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 20, right: 20, top: 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: p.border2,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(widget.title,
              style: GoogleFonts.syne(
                  fontSize: 20, fontWeight: FontWeight.w800,
                  color: p.text)),
          const SizedBox(height: 20),

          // Time picker
          Text('TIME', style: GoogleFonts.dmMono(
              fontSize: 10, color: p.muted,
              letterSpacing: 0.8, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: _pickTime,
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: p.bg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border2),
              ),
              child: Row(children: [
                const Icon(Icons.access_time,
                    color: AppColors.green, size: 18),
                const SizedBox(width: 10),
                Text(_time12,
                    style: GoogleFonts.dmMono(
                        color: p.text, fontSize: 16,
                        fontWeight: FontWeight.w500)),
                const Spacer(),
                Icon(Icons.arrow_drop_down, color: p.muted),
              ]),
            ),
          ),

          const SizedBox(height: 16),

          // Label
          Text('LABEL', style: GoogleFonts.dmMono(
              fontSize: 10, color: p.muted,
              letterSpacing: 0.8, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: _labelCtrl,
            style: GoogleFonts.dmMono(color: p.text),
            decoration: InputDecoration(
              hintText: 'e.g. Morning, After lunch…',
              prefixIcon: Icon(Icons.label_outline,
                  color: p.muted, size: 18),
            ),
          ),

          const SizedBox(height: 16),

          // Priority selector
          Text('PRIORITY', style: GoogleFonts.dmMono(
              fontSize: 10, color: p.muted,
              letterSpacing: 0.8, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(children: [
            _PriorityPill(
              priority: DosePriority.high,
              color: AppColors.red,
              selected: _priority == DosePriority.high,
              onTap: () => setState(() => _priority = DosePriority.high),
            ),
            const SizedBox(width: 10),
            _PriorityPill(
              priority: DosePriority.medium,
              color: AppColors.orange,
              selected: _priority == DosePriority.medium,
              onTap: () => setState(() => _priority = DosePriority.medium),
            ),
            const SizedBox(width: 10),
            _PriorityPill(
              priority: DosePriority.low,
              color: AppColors.green,
              selected: _priority == DosePriority.low,
              onTap: () => setState(() => _priority = DosePriority.low),
            ),
          ]),

          const SizedBox(height: 24),
          ScaleTap(
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving
                    ? null
                    : () async {
                        final nav = Navigator.of(context);
                        setState(() => _saving = true);
                        await widget.onSave(
                            _timeStr,
                            _labelCtrl.text.trim().isEmpty
                                ? 'Dose'
                                : _labelCtrl.text.trim(),
                            _priority);
                        nav.pop();
                      },
                child: _saving
                    ? const SizedBox(width: 18, height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.black))
                    : const Text('Save'),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _PriorityPill extends StatelessWidget {
  final DosePriority priority;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _PriorityPill({
    required this.priority,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.12) : p.bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? color : AppColors.border2,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(children: [
            Container(
              width: 8, height: 8,
              decoration: BoxDecoration(
                color: selected ? color : color.withValues(alpha: 0.35),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(height: 4),
            Text(priority.label,
                style: GoogleFonts.dmMono(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? color : p.muted)),
          ]),
        ),
      ),
    );
  }
}
