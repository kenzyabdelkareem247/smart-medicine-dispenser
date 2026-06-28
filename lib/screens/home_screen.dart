// lib/screens/home_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';
import '../theme.dart';
import '../theme_controller.dart';
import '../models/models.dart';
import '../services/firebase_service.dart';
import '../services/notification_service.dart';
import 'dashboard_tab.dart';
import 'schedule_tab.dart';
import 'log_tab.dart';
import 'analytics_tab.dart';
import 'settings_screen.dart';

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
  DeviceStatus?    _status;
  List<DoseEvent>  _events = [];
  List<DoseSlot>   _schedule = [];
  DoseCounter?     _counter;
  AdherenceStatus? _adherenceStatus;
  bool _adherenceFetched = false;
  bool _online = true;
  Timer? _timer;
  int _lastEmergencyTs = 0;

  @override
  void initState() {
    super.initState();
    _initAndStart();
  }

  // Load the last-seen emergency timestamp before the first poll so we never
  // re-notify for an emergency that was already seen in a previous session.
  Future<void> _initAndStart() async {
    final prefs = await SharedPreferences.getInstance();
    _lastEmergencyTs = prefs.getInt('last_emergency_ts') ?? 0;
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
        _svc.getAdherenceStatus(),
      ]);
      if (mounted) {
        final newEvents = results[1] as List<DoseEvent>;
        setState(() {
          _status          = results[0] as DeviceStatus?;
          _events          = newEvents;
          _schedule        = results[2] as List<DoseSlot>;
          _counter         = results[3] as DoseCounter?;
          _adherenceStatus = results[4] as AdherenceStatus?;
          _adherenceFetched = true;
          _online          = true;
        });
        _checkEmergency(newEvents);
      }
    } catch (_) {
      if (mounted) setState(() => _online = false);
    }
  }

  void _checkEmergency(List<DoseEvent> events) {
    final emergencies = events.where((e) => e.event == 'EMERGENCY').toList();
    if (emergencies.isEmpty) return;
    // Events are sorted descending by timestamp; first = most recent.
    final latest = emergencies.first;
    if (latest.timestamp > _lastEmergencyTs) {
      _lastEmergencyTs = latest.timestamp;
      SharedPreferences.getInstance()
          .then((p) => p.setInt('last_emergency_ts', _lastEmergencyTs));
      NotificationService.instance.showEmergency(latest.datetime);
    }
  }

  void _signOut() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) Navigator.pushReplacementNamed(context, '/login');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tc = ThemeControllerScope.of(context);
    final analytics = Analytics.compute(_events);

    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: Image.asset(
              'assets/logo2.png',
              width: 28, height: 28,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('CareHub',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.syne(
                      fontSize: 16, fontWeight: FontWeight.w800)),
              Text(AppConfig.deviceId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.dmMono(
                      fontSize: 10, color: p.muted)),
            ]),
          ),
          const SizedBox(width: 8),
        ]),
        actions: [
          // Role badge
          Container(
            margin: const EdgeInsets.only(right: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: (widget.role == UserRole.caregiver
                  ? AppColors.blue : AppColors.purple).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: (widget.role == UserRole.caregiver
                    ? AppColors.blue : AppColors.purple).withValues(alpha: 0.3),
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
                  color: AppColors.green.withValues(alpha: 0.5),
                  blurRadius: 4, spreadRadius: 1)] : null,
              ),
            ),
          ),
          // Settings
          IconButton(
            icon: const Icon(Icons.settings_outlined, size: 18),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => SettingsScreen(controller: tc)),
            ),
            color: p.muted,
          ),
          // Sign out
          IconButton(
            icon: const Icon(Icons.logout_outlined, size: 18),
            onPressed: _signOut,
            color: p.muted,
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
            adherenceStatus: _adherenceStatus,
            adherenceFetched: _adherenceFetched,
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
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.border)),
        ),
        child: NavigationBar(
          backgroundColor: p.surface,
          indicatorColor: AppColors.green.withValues(alpha: 0.15),
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard, color: AppColors.green),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.schedule_outlined),
              selectedIcon: Icon(Icons.schedule, color: AppColors.green),
              label: 'Schedule',
            ),
            NavigationDestination(
              icon: Icon(Icons.list_alt_outlined),
              selectedIcon: Icon(Icons.list_alt, color: AppColors.green),
              label: 'Log',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart, color: AppColors.green),
              label: 'Analytics',
            ),
          ],
        ),
      ),
    );
  }
}
