// lib/screens/home_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import '../config.dart';
import '../theme.dart';
import '../models/models.dart';
import '../services/firebase_service.dart';
import 'dashboard_tab.dart';
import 'schedule_tab.dart';
import 'log_tab.dart';
import 'analytics_tab.dart';

class HomeScreen extends StatefulWidget {
  final UserRole role;
  const HomeScreen({super.key, required this.role});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _svc = FirebaseService();
  int _tab = 0;

  // Data
  DeviceStatus? _status;
  List<DoseEvent> _events = [];
  List<DoseSlot>  _schedule = [];
  DoseCounter?    _counter;
  bool _online = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _refresh());
  }

  @override
  void dispose() { _timer?.cancel(); super.dispose(); }

  Future<void> _refresh() async {
    try {
      final results = await Future.wait([
        _svc.getStatus(),
        _svc.getEvents(),
        _svc.getSchedule(),
        _svc.getCounter(),
      ]);
      if (mounted) {
        setState(() {
          _status   = results[0] as DeviceStatus?;
          _events   = results[1] as List<DoseEvent>;
          _schedule = results[2] as List<DoseSlot>;
          _counter  = results[3] as DoseCounter?;
          _online   = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _online = false);
    }
  }

  void _signOut() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) Navigator.pushReplacementNamed(context, '/login');
  }

  @override
  Widget build(BuildContext context) {
    final analytics = Analytics.compute(_events);

    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          Container(
            width: 28, height: 28,
            decoration: BoxDecoration(
                color: AppColors.green,
                borderRadius: BorderRadius.circular(7)),
            child: const Center(
                child: Text('💊', style: TextStyle(fontSize: 14))),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('MedDispenser',
                style: GoogleFonts.syne(
                    fontSize: 16, fontWeight: FontWeight.w800)),
            Text(AppConfig.deviceId,
                style: GoogleFonts.dmMono(
                    fontSize: 10, color: AppColors.muted)),
          ]),
        ]),
        actions: [
          // Role badge
          Container(
            margin: const EdgeInsets.only(right: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: (widget.role == UserRole.caregiver
                  ? AppColors.blue : AppColors.purple).withOpacity(0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: (widget.role == UserRole.caregiver
                    ? AppColors.blue : AppColors.purple).withOpacity(0.3),
              ),
            ),
            child: Text(
              '${widget.role.emoji} ${widget.role.label}',
              style: GoogleFonts.dmMono(
                  fontSize: 10,
                  color: widget.role == UserRole.caregiver
                      ? AppColors.blue : AppColors.purple,
                  fontWeight: FontWeight.w600),
            ),
          ),
          // Online dot
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Container(
              width: 8, height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _online ? AppColors.green : AppColors.red,
                boxShadow: _online ? [BoxShadow(
                  color: AppColors.green.withOpacity(0.5),
                  blurRadius: 4, spreadRadius: 1)] : null,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout_outlined, size: 18),
            onPressed: _signOut,
            color: AppColors.muted,
          ),
        ],
      ),

      body: IndexedStack(
        index: _tab,
        children: [
          DashboardTab(
            status: _status,
            events: _events,
            counter: _counter,
            role: widget.role,
            onRefill: () async {
              await _svc.refill();
              _refresh();
            },
          ),
          ScheduleTab(
            schedule: _schedule,
            role: widget.role,
            svc: _svc,
            onChanged: _refresh,
          ),
          LogTab(
            events: _events,
            role: widget.role,
            onClear: () async {
              await _svc.clearEvents();
              _refresh();
            },
          ),
          AnalyticsTab(analytics: analytics, events: _events),
        ],
      ),

      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          backgroundColor: AppColors.surface,
          indicatorColor: AppColors.green.withOpacity(0.15),
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.dashboard_outlined),
              selectedIcon: const Icon(Icons.dashboard, color: AppColors.green),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: const Icon(Icons.schedule_outlined),
              selectedIcon: const Icon(Icons.schedule, color: AppColors.green),
              label: 'Schedule',
            ),
            NavigationDestination(
              icon: const Icon(Icons.list_alt_outlined),
              selectedIcon: const Icon(Icons.list_alt, color: AppColors.green),
              label: 'Log',
            ),
            NavigationDestination(
              icon: const Icon(Icons.bar_chart_outlined),
              selectedIcon: const Icon(Icons.bar_chart, color: AppColors.green),
              label: 'Analytics',
            ),
          ],
        ),
      ),
    );
  }
}
