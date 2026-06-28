// lib/screens/log_tab.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../config.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

class LogTab extends StatelessWidget {
  final List<DoseEvent> events;
  final UserRole role;
  final VoidCallback onClear;

  const LogTab({
    super.key,
    required this.events,
    required this.role,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Header row
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: SectionHeader(
            title: '📋 EVENT LOG',
            trailing: role.canWrite
                ? TextButton.icon(
                    onPressed: () => _confirmClear(context),
                    icon: const Icon(Icons.delete_outline,
                        size: 14, color: AppColors.red),
                    label: Text('Clear log',
                        style: GoogleFonts.dmMono(
                            fontSize: 11, color: AppColors.red)),
                  )
                : null,
          ),
        ),

        // List
        Expanded(
          child: events.isEmpty
              ? Center(
                  child: Text('No events yet.',
                      style: GoogleFonts.dmMono(
                          color: context.palette.muted, fontSize: 13)))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: events.length,
                  itemBuilder: (_, i) {
                    final e = events[i];
                    return EventRow(
                      event: e.event,
                      notes: e.notes,
                      datetime: e.datetime,
                      doseLabel: e.doseLabel,
                      isLate: e.isLate,
                      delayLabel: e.delayLabel,
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _confirmClear(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: context.palette.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: context.palette.border)),
        title: Text('Clear Log',
            style: GoogleFonts.syne(
                color: context.palette.text, fontWeight: FontWeight.w800)),
        content: Text('Delete all event history from Firebase?',
            style: GoogleFonts.dmMono(
                color: context.palette.muted, fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel',
                style: GoogleFonts.dmMono(color: context.palette.muted)),
          ),
          ElevatedButton(
            onPressed: () { Navigator.pop(context); onClear(); },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
            child: const Text('Clear', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
