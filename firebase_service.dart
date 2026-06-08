// lib/services/firebase_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';
import '../models/models.dart';

class FirebaseService {
  // ── Generic GET ────────────────────────────────────────────
  Future<Map<String, dynamic>?> _get(String path) async {
    try {
      final res = await http
          .get(Uri.parse(AppConfig.dbUrl(path)))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200 && res.body != 'null') {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  // ── Generic PUT ────────────────────────────────────────────
  Future<bool> _put(String path, Map<String, dynamic> data) async {
    try {
      final res = await http
          .put(Uri.parse(AppConfig.dbUrl(path)),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(data))
          .timeout(const Duration(seconds: 10));
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  // ── Generic POST ───────────────────────────────────────────
  Future<bool> _post(String path, Map<String, dynamic> data) async {
    try {
      final res = await http
          .post(Uri.parse(AppConfig.dbUrl(path)),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(data))
          .timeout(const Duration(seconds: 10));
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  // ── Generic DELETE ─────────────────────────────────────────
  Future<bool> _delete(String path) async {
    try {
      final res = await http
          .delete(Uri.parse(AppConfig.dbUrl(path)))
          .timeout(const Duration(seconds: 10));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ── Status ─────────────────────────────────────────────────
  Future<DeviceStatus?> getStatus() async {
    final data = await _get('/status');
    return data != null ? DeviceStatus.fromMap(data) : null;
  }

  // ── Events ─────────────────────────────────────────────────
  Future<List<DoseEvent>> getEvents() async {
    final data = await _get('/events');
    if (data == null) return [];
    return data.entries
        .map((e) => DoseEvent.fromMap(e.key, e.value as Map))
        .toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  Future<bool> clearEvents() => _delete('/events');

  // ── Schedule ───────────────────────────────────────────────
  Future<List<DoseSlot>> getSchedule() async {
    final data = await _get('/schedule');
    if (data == null) return [];
    return data.entries
        .map((e) => DoseSlot.fromMap(e.key, e.value as Map))
        .toList()
      ..sort((a, b) => a.time.compareTo(b.time));
  }

  Future<bool> addDose(String time, String label) =>
      _post('/schedule', {'time': time, 'label': label});

  Future<bool> updateDose(String key, String time, String label) =>
      _put('/schedule/$key', {'time': time, 'label': label});

  Future<bool> deleteDose(String key) => _delete('/schedule/$key');

  // ── Dose Counter ───────────────────────────────────────────
  Future<DoseCounter?> getCounter() async {
    final data = await _get('/counter');
    return data != null ? DoseCounter.fromMap(data) : null;
  }

  Future<bool> refill() => _put('/counter', {
        'remaining': AppConfig.dispenserCapacity,
        'refilled_at': DateTime.now().toIso8601String(),
      });
}
