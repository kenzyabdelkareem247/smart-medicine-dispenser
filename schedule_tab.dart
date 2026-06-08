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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionHeader(
          title: '📅 DOSE SCHEDULE',
          trailing: Text('${schedule.length}/day',
              style: GoogleFonts.dmMono(
                  fontSize: 11, color: AppColors.muted)),
        ),

        if (schedule.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Center(
              child: Text('No doses scheduled yet.',
                  style: GoogleFonts.dmMono(
                      color: AppColors.muted, fontSize: 13)),
            ),
          )
        else
          ...schedule.asMap().entries.map((entry) => _SlotCard(
                slot: entry.value,
                role: role,
                onEdit: (k, t, l) => _showEditSheet(context, k, t, l),
                onDelete: (k) => _confirmDelete(context, k),
              ).animate(delay: (entry.key * 60).ms).fadeIn().slideX(begin: 0.05)),

        if (role.canWrite) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _showAddSheet(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Dose'),
            ),
          ),
        ],
      ],
    );
  }

  void _showAddSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      isScrollControlled: true,
      builder: (_) => _DoseForm(
        title: 'Add Dose',
        onSave: (time, label) async {
          await svc.addDose(time, label);
          onChanged();
        },
      ),
    );
  }

  void _showEditSheet(
      BuildContext context, String key, String time, String label) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      isScrollControlled: true,
      builder: (_) => _DoseForm(
        title: 'Edit Dose',
        initialTime: time,
        initialLabel: label,
        onSave: (t, l) async {
          await svc.updateDose(key, t, l);
          onChanged();
        },
      ),
    );
  }

  void _confirmDelete(BuildContext context, String key) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.border)),
        title: Text('Delete Dose',
            style: GoogleFonts.syne(
                color: AppColors.text, fontWeight: FontWeight.w800)),
        content: Text('Remove this dose from the schedule?',
            style: GoogleFonts.dmMono(color: AppColors.muted, fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel',
                style: GoogleFonts.dmMono(color: AppColors.muted)),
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
  final void Function(String, String, String) onEdit;
  final void Function(String) onDelete;

  const _SlotCard({
    required this.slot,
    required this.role,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(children: [
          Text(slot.time12h,
              style: GoogleFonts.dmMono(
                  fontSize: 16, color: AppColors.green,
                  fontWeight: FontWeight.w500)),
          const SizedBox(width: 14),
          Expanded(
            child: Text(slot.label,
                style: GoogleFonts.spaceGrotesk(
                    fontSize: 14, color: AppColors.text)),
          ),
          if (role.canWrite) ...[
            IconButton(
              icon: const Icon(Icons.edit_outlined,
                  color: AppColors.blue, size: 18),
              onPressed: () => onEdit(slot.key, slot.time, slot.label),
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

class _DoseForm extends StatefulWidget {
  final String title;
  final String? initialTime;
  final String? initialLabel;
  final Future<void> Function(String time, String label) onSave;

  const _DoseForm({
    required this.title,
    this.initialTime,
    this.initialLabel,
    required this.onSave,
  });

  @override
  State<_DoseForm> createState() => _DoseFormState();
}

class _DoseFormState extends State<_DoseForm> {
  late TimeOfDay _time;
  late TextEditingController _labelCtrl;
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
  }

  @override
  void dispose() { _labelCtrl.dispose(); super.dispose(); }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          timePickerTheme: const TimePickerThemeData(
            backgroundColor: AppColors.surface,
            hourMinuteColor: AppColors.surface2,
            dialBackgroundColor: AppColors.surface2,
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
  Widget build(BuildContext context) => Padding(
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
                  color: AppColors.border2,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(widget.title,
                style: GoogleFonts.syne(
                    fontSize: 20, fontWeight: FontWeight.w800,
                    color: AppColors.text)),
            const SizedBox(height: 20),

            // Time picker
            Text('TIME', style: GoogleFonts.dmMono(
                fontSize: 10, color: AppColors.muted,
                letterSpacing: 0.8, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: _pickTime,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border2),
                ),
                child: Row(children: [
                  const Icon(Icons.access_time,
                      color: AppColors.green, size: 18),
                  const SizedBox(width: 10),
                  Text(_time12,
                      style: GoogleFonts.dmMono(
                          color: AppColors.text, fontSize: 16,
                          fontWeight: FontWeight.w500)),
                  const Spacer(),
                  const Icon(Icons.arrow_drop_down,
                      color: AppColors.muted),
                ]),
              ),
            ),

            const SizedBox(height: 16),

            // Label
            Text('LABEL', style: GoogleFonts.dmMono(
                fontSize: 10, color: AppColors.muted,
                letterSpacing: 0.8, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            TextField(
              controller: _labelCtrl,
              style: GoogleFonts.dmMono(color: AppColors.text),
              decoration: const InputDecoration(
                hintText: 'e.g. Morning, After lunch…',
                prefixIcon: Icon(Icons.label_outline,
                    color: AppColors.muted, size: 18),
              ),
            ),

            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving
                    ? null
                    : () async {
                        setState(() => _saving = true);
                        await widget.onSave(
                            _timeStr,
                            _labelCtrl.text.trim().isEmpty
                                ? 'Dose'
                                : _labelCtrl.text.trim());
                        if (mounted) Navigator.pop(context);
                      },
                child: _saving
                    ? const SizedBox(width: 18, height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.black))
                    : const Text('Save'),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      );
}
