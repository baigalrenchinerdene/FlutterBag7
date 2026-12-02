import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';

SupabaseClient get db => Supabase.instance.client;

/// Every backend call lives here so the screens stay simple.
class Api {
  static String get uid => db.auth.currentUser!.id;
  static bool get signedIn => db.auth.currentSession != null;

  /// Bump this to make the role router reload the profile/salon (e.g. after salon registration).
  static final ValueNotifier<int> sessionChanged = ValueNotifier<int>(0);

  // ---------- Auth & profile ----------
  static Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    required bool owner,
  }) =>
      db.auth.signUp(email: email, password: password, data: {
        'full_name': fullName,
        'phone': phone,
        'role': owner ? 'owner' : 'customer',
      });

  static Future<AuthResponse> signIn(String email, String password) =>
      db.auth.signInWithPassword(email: email, password: password);

  static Future<void> signOut() => db.auth.signOut();

  static Future<Profile> myProfile() async => Profile.fromJson(
      await db.from('profiles').select().eq('id', uid).single());

  // ---------- Photos ----------
  static Future<String> uploadPhoto(Uint8List bytes, String prefix) async {
    final path = '$uid/$prefix-${DateTime.now().millisecondsSinceEpoch}.jpg';
    await db.storage.from('salon-photos').uploadBinary(
          path,
          bytes,
          fileOptions:
              const FileOptions(contentType: 'image/jpeg', upsert: true),
        );
    return db.storage.from('salon-photos').getPublicUrl(path);
  }

  // ---------- Customer: browsing ----------
  static Future<List<Salon>> salons() async {
    final rows =
        await db.from('salons').select().eq('status', 'approved').order('name');
    return rows.map<Salon>((r) => Salon.fromJson(r)).toList();
  }

  static Future<List<Service>> services(String salonId,
      {bool all = false}) async {
    var q = db.from('services').select().eq('salon_id', salonId);
    if (!all) q = q.eq('active', true);
    final rows = await q.order('price');
    return rows.map<Service>((r) => Service.fromJson(r)).toList();
  }

  static Future<List<Stylist>> stylists(String salonId,
      {bool all = false}) async {
    var q = db.from('stylists').select().eq('salon_id', salonId);
    if (!all) q = q.eq('active', true);
    final rows = await q.order('name');
    return rows.map<Stylist>((r) => Stylist.fromJson(r)).toList();
  }

  static Future<List<DateTime>> daysOff(String salonId) async {
    final rows = await db
        .from('salon_days_off')
        .select()
        .eq('salon_id', salonId)
        .order('day');
    return rows.map<DateTime>((r) => DateTime.parse(r['day'])).toList();
  }

  static Future<List<BusySlot>> busySlots(
      String stylistId, DateTime from, DateTime to) async {
    final rows = await db.rpc('get_busy_slots', params: {
      'p_stylist': stylistId,
      'p_from': from.toUtc().toIso8601String(),
      'p_to': to.toUtc().toIso8601String(),
    }) as List;
    return rows
        .map((r) => BusySlot(
              DateTime.parse(r['starts_at']).toLocal(),
              DateTime.parse(r['ends_at']).toLocal(),
            ))
        .toList();
  }

  // ---------- Customer: booking, paying, cancelling ----------
  static Future<void> book({
    required String serviceId,
    required String stylistId,
    required DateTime startsAt,
    String? notes,
  }) async {
    await db.rpc('book_appointment', params: {
      'p_service': serviceId,
      'p_stylist': stylistId,
      'p_starts_at': startsAt.toUtc().toIso8601String(),
      'p_notes': (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
    });
  }

  static const _apptSelect =
      '*, salons(name,address,penalty_amount,bank_name,bank_account_name,bank_account_number), '
      'services(name), stylists(name)';

  static Future<List<Appointment>> myAppointments() async {
    final rows = await db
        .from('appointments')
        .select(_apptSelect)
        .eq('customer_id', uid)
        .order('starts_at', ascending: false);
    return rows.map<Appointment>((r) => Appointment.fromJson(r)).toList();
  }

  static Future<List<Penalty>> myPenalties() async {
    final rows = await db
        .from('penalties')
        .select(
            '*, salons(name,bank_name,bank_account_name,bank_account_number), '
            'appointments(starts_at, services(name))')
        .eq('customer_id', uid)
        .order('created_at', ascending: false);
    return rows.map<Penalty>((r) => Penalty.fromJson(r)).toList();
  }

  /// Returns the penalty amount charged (0 = free cancellation).
  static Future<num> cancel(String id) async {
    final r = await db.rpc('cancel_appointment', params: {'p_id': id});
    return (r as num?) ?? 0;
  }

  static Future<void> payAppointment(String id, String method) =>
      db.rpc('pay_appointment', params: {'p_id': id, 'p_method': method});

  static Future<void> payPenalty(String id, String method) =>
      db.rpc('pay_penalty', params: {'p_id': id, 'p_method': method});

  // ---------- Owner ----------
  static Future<Salon?> mySalon() async {
    final r =
        await db.from('salons').select().eq('owner_id', uid).maybeSingle();
    return r == null ? null : Salon.fromJson(r);
  }

  static Future<void> createSalon(Map<String, dynamic> data) =>
      db.from('salons').insert({...data, 'owner_id': uid});

  static Future<void> updateSalon(String id, Map<String, dynamic> data) =>
      db.from('salons').update(data).eq('id', id);

  static Future<void> resubmitSalon() => db.rpc('owner_resubmit_salon');

  static Future<List<Appointment>> ownerAppointments() async {
    final rows = await db
        .from('appointments')
        .select(
            '*, customer:profiles(full_name,phone), services(name), stylists(name)')
        .order('starts_at', ascending: false);
    return rows.map<Appointment>((r) => Appointment.fromJson(r)).toList();
  }

  static Future<List<Penalty>> ownerPenalties() async {
    final rows = await db
        .from('penalties')
        .select(
            '*, customer:profiles(full_name,phone), appointments(starts_at, services(name))')
        .order('created_at', ascending: false);
    return rows.map<Penalty>((r) => Penalty.fromJson(r)).toList();
  }

  static Future<void> confirmPayment(String id, String method) =>
      db.rpc('owner_confirm_payment', params: {'p_id': id, 'p_method': method});

  static Future<void> markNoShow(String id) =>
      db.rpc('owner_mark_no_show', params: {'p_id': id});

  static Future<void> ownerCancel(String id) =>
      db.rpc('owner_cancel_appointment', params: {'p_id': id});

  static Future<void> markPenaltyPaid(String id, String method) => db
      .rpc('owner_mark_penalty_paid', params: {'p_id': id, 'p_method': method});

  static Future<void> saveService(
    String salonId, {
    String? id,
    required String name,
    String? description,
    required int duration,
    required num price,
    required bool active,
  }) async {
    final data = {
      'salon_id': salonId,
      'name': name,
      'description':
          (description == null || description.isEmpty) ? null : description,
      'duration_minutes': duration,
      'price': price,
      'active': active,
    };
    if (id == null) {
      await db.from('services').insert(data);
    } else {
      await db.from('services').update(data).eq('id', id);
    }
  }

  static Future<void> saveStylist(
    String salonId, {
    String? id,
    required String name,
    String? photoUrl,
    int? careerStartYear,
    String? bio,
    required bool active,
  }) async {
    final data = {
      'salon_id': salonId,
      'name': name,
      'photo_url': photoUrl,
      'career_start_year': careerStartYear,
      'bio': (bio == null || bio.isEmpty) ? null : bio,
      'active': active,
    };
    if (id == null) {
      await db.from('stylists').insert(data);
    } else {
      await db.from('stylists').update(data).eq('id', id);
    }
  }

  static Future<void> addDayOff(String salonId, DateTime day) =>
      db.from('salon_days_off').upsert(
          {'salon_id': salonId, 'day': DateFormat('yyyy-MM-dd').format(day)});

  static Future<void> removeDayOff(String salonId, DateTime day) => db
      .from('salon_days_off')
      .delete()
      .eq('salon_id', salonId)
      .eq('day', DateFormat('yyyy-MM-dd').format(day));

  // ---------- Admin ----------
  static Future<List<Salon>> allSalons() async {
    final rows = await db
        .from('salons')
        .select('*, owner:profiles(full_name,phone)')
        .order('created_at', ascending: false);
    return rows.map<Salon>((r) => Salon.fromJson(r)).toList();
  }

  static Future<void> reviewSalon(String id, String status, {String? reason}) =>
      db.rpc('admin_review_salon',
          params: {'p_salon': id, 'p_status': status, 'p_reason': reason});
}
