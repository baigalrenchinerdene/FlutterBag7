import 'package:flutter/material.dart';

TimeOfDay parseTime(String s) {
  final p = s.split(':');
  return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
}

String timeToDb(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

String timeLabel(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

class Profile {
  final String id, fullName, role;
  final String? phone;
  Profile(
      {required this.id,
      required this.fullName,
      required this.role,
      this.phone});

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'],
        fullName: j['full_name'] ?? '',
        role: j['role'],
        phone: j['phone'],
      );
}

class Salon {
  final String id,
      ownerId,
      name,
      address,
      phone,
      photoUrl,
      openTime,
      closeTime,
      status;
  final String? district,
      description,
      bankName,
      bankAccountName,
      bankAccountNumber;
  final String? rejectionReason, ownerName, ownerPhone;
  final num penaltyAmount;
  final DateTime createdAt;

  Salon({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.address,
    required this.phone,
    required this.photoUrl,
    required this.openTime,
    required this.closeTime,
    required this.status,
    required this.penaltyAmount,
    required this.createdAt,
    this.district,
    this.description,
    this.bankName,
    this.bankAccountName,
    this.bankAccountNumber,
    this.rejectionReason,
    this.ownerName,
    this.ownerPhone,
  });

  factory Salon.fromJson(Map<String, dynamic> j) {
    final owner = j['owner'] as Map<String, dynamic>?;
    return Salon(
      id: j['id'],
      ownerId: j['owner_id'],
      name: j['name'],
      address: j['address'],
      district: j['district'],
      phone: j['phone'],
      description: j['description'],
      photoUrl: j['storefront_photo_url'],
      openTime: j['open_time'],
      closeTime: j['close_time'],
      bankName: j['bank_name'],
      bankAccountName: j['bank_account_name'],
      bankAccountNumber: j['bank_account_number'],
      penaltyAmount: j['penalty_amount'] ?? 10000,
      status: j['status'],
      rejectionReason: j['rejection_reason'],
      createdAt: DateTime.parse(j['created_at']).toLocal(),
      ownerName: owner?['full_name'],
      ownerPhone: owner?['phone'],
    );
  }

  TimeOfDay get open => parseTime(openTime);
  TimeOfDay get close => parseTime(closeTime);
  String get hoursLabel =>
      '${openTime.substring(0, 5)} - ${closeTime.substring(0, 5)}';
  String get area =>
      district == null || district!.isEmpty ? address : '$district, $address';
  bool get hasBank => (bankAccountNumber ?? '').isNotEmpty;
}

class Service {
  final String id, salonId, name;
  final String? description;
  final int durationMinutes;
  final num price;
  final bool active;

  Service({
    required this.id,
    required this.salonId,
    required this.name,
    required this.durationMinutes,
    required this.price,
    required this.active,
    this.description,
  });

  factory Service.fromJson(Map<String, dynamic> j) => Service(
        id: j['id'],
        salonId: j['salon_id'],
        name: j['name'],
        description: j['description'],
        durationMinutes: j['duration_minutes'],
        price: j['price'],
        active: j['active'] ?? true,
      );
}

class Stylist {
  final String id, salonId, name;
  final String? photoUrl, bio;
  final int? careerStartYear;
  final bool active;

  Stylist({
    required this.id,
    required this.salonId,
    required this.name,
    required this.active,
    this.photoUrl,
    this.bio,
    this.careerStartYear,
  });

  factory Stylist.fromJson(Map<String, dynamic> j) => Stylist(
        id: j['id'],
        salonId: j['salon_id'],
        name: j['name'],
        photoUrl: j['photo_url'],
        bio: j['bio'],
        careerStartYear: j['career_start_year'],
        active: j['active'] ?? true,
      );

  /// Total years in the profession, calculated from the start year.
  int? get experienceYears =>
      careerStartYear == null ? null : DateTime.now().year - careerStartYear!;
}

class BusySlot {
  final DateTime start, end;
  BusySlot(this.start, this.end);
}

class Appointment {
  final String id, status, salonId, serviceName, stylistName;
  final DateTime startsAt, endsAt;
  final num price;
  final String? notes, paymentMethod, cancelledBy;
  final DateTime? paidAt;
  // customer side
  final String? salonName,
      salonAddress,
      bankName,
      bankAccountName,
      bankAccountNumber;
  final num? salonPenalty;
  // owner side
  final String? customerName, customerPhone;

  Appointment({
    required this.id,
    required this.status,
    required this.salonId,
    required this.serviceName,
    required this.stylistName,
    required this.startsAt,
    required this.endsAt,
    required this.price,
    this.notes,
    this.paymentMethod,
    this.cancelledBy,
    this.paidAt,
    this.salonName,
    this.salonAddress,
    this.bankName,
    this.bankAccountName,
    this.bankAccountNumber,
    this.salonPenalty,
    this.customerName,
    this.customerPhone,
  });

  factory Appointment.fromJson(Map<String, dynamic> j) {
    final salon = j['salons'] as Map<String, dynamic>?;
    final svc = j['services'] as Map<String, dynamic>?;
    final sty = j['stylists'] as Map<String, dynamic>?;
    final cust = j['customer'] as Map<String, dynamic>?;
    return Appointment(
      id: j['id'],
      status: j['status'],
      salonId: j['salon_id'],
      serviceName: svc?['name'] ?? '',
      stylistName: sty?['name'] ?? '',
      startsAt: DateTime.parse(j['starts_at']).toLocal(),
      endsAt: DateTime.parse(j['ends_at']).toLocal(),
      price: j['price'],
      notes: j['notes'],
      paymentMethod: j['payment_method'],
      cancelledBy: j['cancelled_by'],
      paidAt:
          j['paid_at'] == null ? null : DateTime.parse(j['paid_at']).toLocal(),
      salonName: salon?['name'],
      salonAddress: salon?['address'],
      salonPenalty: salon?['penalty_amount'],
      bankName: salon?['bank_name'],
      bankAccountName: salon?['bank_account_name'],
      bankAccountNumber: salon?['bank_account_number'],
      customerName: cust?['full_name'],
      customerPhone: cust?['phone'],
    );
  }

  /// The appointment time has started/passed but nothing was paid yet.
  bool get isDue => status == 'confirmed' && !startsAt.isAfter(DateTime.now());
  bool get isUpcoming => status == 'confirmed' && startsAt.isAfter(DateTime.now());
  bool get isFreeCancel => startsAt.difference(DateTime.now()).inHours >= 24;
}

class Penalty {
  final String id, reason, status, salonId;
  final num amount;
  final DateTime createdAt;
  final DateTime? paidAt;
  final String? paymentMethod,
      salonName,
      bankName,
      bankAccountName,
      bankAccountNumber;
  final String? customerName, customerPhone, serviceName;
  final DateTime? appointmentStart;

  Penalty({
    required this.id,
    required this.reason,
    required this.status,
    required this.salonId,
    required this.amount,
    required this.createdAt,
    this.paidAt,
    this.paymentMethod,
    this.salonName,
    this.bankName,
    this.bankAccountName,
    this.bankAccountNumber,
    this.customerName,
    this.customerPhone,
    this.serviceName,
    this.appointmentStart,
  });

  factory Penalty.fromJson(Map<String, dynamic> j) {
    final salon = j['salons'] as Map<String, dynamic>?;
    final cust = j['customer'] as Map<String, dynamic>?;
    final appt = j['appointments'] as Map<String, dynamic>?;
    final svc = appt?['services'] as Map<String, dynamic>?;
    return Penalty(
      id: j['id'],
      reason: j['reason'],
      status: j['status'],
      salonId: j['salon_id'],
      amount: j['amount'],
      createdAt: DateTime.parse(j['created_at']).toLocal(),
      paidAt:
          j['paid_at'] == null ? null : DateTime.parse(j['paid_at']).toLocal(),
      paymentMethod: j['payment_method'],
      salonName: salon?['name'],
      bankName: salon?['bank_name'],
      bankAccountName: salon?['bank_account_name'],
      bankAccountNumber: salon?['bank_account_number'],
      customerName: cust?['full_name'],
      customerPhone: cust?['phone'],
      serviceName: svc?['name'],
      appointmentStart: appt?['starts_at'] == null
          ? null
          : DateTime.parse(appt!['starts_at']).toLocal(),
    );
  }

  bool get isUnpaid => status == 'unpaid';
}
