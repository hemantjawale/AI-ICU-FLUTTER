import 'package:supabase_flutter/supabase_flutter.dart';

// ─────────────────────────────────────────────
//  Patient model
// ─────────────────────────────────────────────
class Patient {
  final String id;
  final String name;
  final String bedNumber;
  final String status; // Stable | Vital | Unconscious
  final int stabilityScore;
  final int? heartRate;
  final int? spo2;
  final String? bloodPressure;
  final int? respiratoryRate;
  final double? temperature;

  Patient({
    required this.id,
    required this.name,
    required this.bedNumber,
    required this.status,
    required this.stabilityScore,
    this.heartRate,
    this.spo2,
    this.bloodPressure,
    this.respiratoryRate,
    this.temperature,
  });

  factory Patient.fromMap(Map<String, dynamic> map) {
    return Patient(
      id: map['id'].toString(),
      name: map['name'] ?? 'Unknown',
      bedNumber: map['bed_number'] ?? 'N/A',
      status: map['status'] ?? 'Stable',
      stabilityScore: map['stability_score'] ?? 100,
      heartRate: map['heart_rate'],
      spo2: map['spo2'],
      bloodPressure: map['blood_pressure'],
      respiratoryRate: map['respiratory_rate'],
      temperature: map['temperature'] != null
          ? (map['temperature'] as num).toDouble()
          : null,
    );
  }

  /// Returns true when the patient is in a high-risk state that should alert a doctor.
  bool get isHighRisk =>
      status == 'Unconscious' ||
      stabilityScore < 50 ||
      (spo2 != null && spo2! < 88) ||
      (heartRate != null && (heartRate! > 120 || heartRate! < 50));

  Patient copyWith({
    String? status,
    int? stabilityScore,
    int? heartRate,
    int? spo2,
    String? bloodPressure,
    int? respiratoryRate,
    double? temperature,
  }) {
    return Patient(
      id: id,
      name: name,
      bedNumber: bedNumber,
      status: status ?? this.status,
      stabilityScore: stabilityScore ?? this.stabilityScore,
      heartRate: heartRate ?? this.heartRate,
      spo2: spo2 ?? this.spo2,
      bloodPressure: bloodPressure ?? this.bloodPressure,
      respiratoryRate: respiratoryRate ?? this.respiratoryRate,
      temperature: temperature ?? this.temperature,
    );
  }
}

// ─────────────────────────────────────────────
//  Prescription model
// ─────────────────────────────────────────────
class Prescription {
  final String id;
  final String patientId;
  final String drug;
  final String dose;
  final String frequency;
  final String prescribedBy;
  final DateTime prescribedAt;
  final bool authorised;

  Prescription({
    required this.id,
    required this.patientId,
    required this.drug,
    required this.dose,
    required this.frequency,
    required this.prescribedBy,
    required this.prescribedAt,
    required this.authorised,
  });

  factory Prescription.fromMap(Map<String, dynamic> map) {
    return Prescription(
      id: map['id'].toString(),
      patientId: map['patient_id'].toString(),
      drug: map['drug'] ?? '',
      dose: map['dose'] ?? '',
      frequency: map['frequency'] ?? '',
      prescribedBy: map['prescribed_by'] ?? 'Doctor',
      prescribedAt: DateTime.parse(map['prescribed_at'] ?? DateTime.now().toIso8601String()),
      authorised: map['authorised'] ?? false,
    );
  }
}

// ─────────────────────────────────────────────
//  LabOrder model
// ─────────────────────────────────────────────
class LabOrder {
  final String id;
  final String patientId;
  final String testName;
  final String status; // pending | dispatched | resulted
  final String? result;
  final DateTime orderedAt;

  LabOrder({
    required this.id,
    required this.patientId,
    required this.testName,
    required this.status,
    this.result,
    required this.orderedAt,
  });

  factory LabOrder.fromMap(Map<String, dynamic> map) {
    return LabOrder(
      id: map['id'].toString(),
      patientId: map['patient_id'].toString(),
      testName: map['test_name'] ?? '',
      status: map['status'] ?? 'pending',
      result: map['result'],
      orderedAt: DateTime.parse(map['ordered_at'] ?? DateTime.now().toIso8601String()),
    );
  }
}

// ─────────────────────────────────────────────
//  RoundNote model
// ─────────────────────────────────────────────
class RoundNote {
  final String id;
  final String patientId;
  final String patientName;
  final String note;
  final String author;
  final DateTime createdAt;

  RoundNote({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.note,
    required this.author,
    required this.createdAt,
  });

  factory RoundNote.fromMap(Map<String, dynamic> map) {
    return RoundNote(
      id: map['id'].toString(),
      patientId: map['patient_id'].toString(),
      patientName: map['patient_name'] ?? 'Unknown',
      note: map['note'] ?? '',
      author: map['author'] ?? 'Doctor',
      createdAt: DateTime.parse(map['created_at'] ?? DateTime.now().toIso8601String()),
    );
  }
}

// ─────────────────────────────────────────────
//  Alert model
// ─────────────────────────────────────────────
class PatientAlert {
  final String id;
  final String patientId;
  final String patientName;
  final String bedNumber;
  final String message;
  final String priority; // HIGH | MEDIUM | LOW
  final bool acknowledged;
  final DateTime createdAt;

  PatientAlert({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.bedNumber,
    required this.message,
    required this.priority,
    required this.acknowledged,
    required this.createdAt,
  });

  factory PatientAlert.fromMap(Map<String, dynamic> map) {
    return PatientAlert(
      id: map['id'].toString(),
      patientId: map['patient_id'].toString(),
      patientName: map['patient_name'] ?? 'Unknown',
      bedNumber: map['bed_number'] ?? 'N/A',
      message: map['message'] ?? '',
      priority: map['priority'] ?? 'LOW',
      acknowledged: map['acknowledged'] ?? false,
      createdAt: DateTime.parse(map['created_at'] ?? DateTime.now().toIso8601String()),
    );
  }
}

// ─────────────────────────────────────────────
//  PatientService  –  centralised Supabase layer
// ─────────────────────────────────────────────
class PatientService {
  final _sb = Supabase.instance.client;

  // ── Auth ──────────────────────────────────
  Future<void> signOut() async => _sb.auth.signOut();

  String? get currentUserId => _sb.auth.currentUser?.id;
  String get currentUserRole =>
      _sb.auth.currentUser?.userMetadata?['role'] as String? ?? 'Nurse';
  String get currentUserName =>
      _sb.auth.currentUser?.userMetadata?['full_name'] as String? ??
      _sb.auth.currentUser?.email ??
      'Staff';

  // ══════════════════════════════════════════
  //  PATIENTS
  // ══════════════════════════════════════════
  Future<List<Patient>> getPatients() async {
    final response = await _sb
        .from('patients')
        .select()
        .order('created_at', ascending: false);
    return (response as List).map((p) => Patient.fromMap(p)).toList();
  }

  Future<Patient?> getPatient(String id) async {
    final response =
        await _sb.from('patients').select().eq('id', id).single();
    return Patient.fromMap(response);
  }

  Future<void> addPatient(String name, String bed) async {
    await _sb.from('patients').insert({
      'name': name,
      'bed_number': bed,
      'status': 'Stable',
      'stability_score': 95,
      'heart_rate': 72,
      'spo2': 98,
      'blood_pressure': '120/80',
      'respiratory_rate': 16,
      'temperature': 36.8,
    });
  }

  Future<void> updatePatientVitals({
    required String id,
    required String status,
    required int stabilityScore,
    required int heartRate,
    required int spo2,
    required String bloodPressure,
    required int respiratoryRate,
    required double temperature,
  }) async {
    await _sb.from('patients').update({
      'status': status,
      'stability_score': stabilityScore,
      'heart_rate': heartRate,
      'spo2': spo2,
      'blood_pressure': bloodPressure,
      'respiratory_rate': respiratoryRate,
      'temperature': temperature,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', id);
  }

  Future<void> updatePatientStatus(String id, String status, int score) async {
    await _sb.from('patients').update({
      'status': status,
      'stability_score': score,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', id);
  }

  Future<void> deletePatient(String id) async {
    await _sb.from('patients').delete().eq('id', id);
  }

  /// Real-time stream of patients table changes.
  RealtimeChannel subscribeToPatients(
      void Function(List<Patient> patients) onData) {
    return _sb
        .channel('patients-realtime')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'patients',
          callback: (payload) async {
            // Refetch all patients on any change
            try {
              final patients = await getPatients();
              onData(patients);
            } catch (_) {}
          },
        )
        .subscribe();
  }

  // ══════════════════════════════════════════
  //  ALERTS
  // ══════════════════════════════════════════
  Future<List<PatientAlert>> getAlerts({bool unacknowledgedOnly = false}) async {
    var query = _sb.from('patient_alerts').select().order('created_at', ascending: false);
    final response = await query;
    final alerts =
        (response as List).map((a) => PatientAlert.fromMap(a)).toList();
    if (unacknowledgedOnly) return alerts.where((a) => !a.acknowledged).toList();
    return alerts;
  }

  Future<void> createAlert({
    required String patientId,
    required String patientName,
    required String bedNumber,
    required String message,
    required String priority,
  }) async {
    await _sb.from('patient_alerts').insert({
      'patient_id': patientId,
      'patient_name': patientName,
      'bed_number': bedNumber,
      'message': message,
      'priority': priority,
      'acknowledged': false,
    });
  }

  Future<void> acknowledgeAlert(String alertId) async {
    await _sb.from('patient_alerts').update({
      'acknowledged': true,
      'acknowledged_at': DateTime.now().toIso8601String(),
      'acknowledged_by': currentUserId,
    }).eq('id', alertId);
  }

  RealtimeChannel subscribeToAlerts(
      void Function(List<PatientAlert> alerts) onData) {
    return _sb
        .channel('alerts-realtime')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'patient_alerts',
          callback: (payload) async {
            try {
              final alerts = await getAlerts(unacknowledgedOnly: true);
              onData(alerts);
            } catch (_) {}
          },
        )
        .subscribe();
  }

  // ══════════════════════════════════════════
  //  PRESCRIPTIONS
  // ══════════════════════════════════════════
  Future<List<Prescription>> getPrescriptions({String? patientId}) async {
    var query = _sb.from('prescriptions').select();
    if (patientId != null) query = query.eq('patient_id', patientId);
    final response = await query.order('prescribed_at', ascending: false);
    return (response as List).map((p) => Prescription.fromMap(p)).toList();
  }

  Future<void> addPrescription({
    required String patientId,
    required String drug,
    required String dose,
    required String frequency,
  }) async {
    await _sb.from('prescriptions').insert({
      'patient_id': patientId,
      'drug': drug,
      'dose': dose,
      'frequency': frequency,
      'prescribed_by': currentUserName,
      'prescribed_at': DateTime.now().toIso8601String(),
      'authorised': false,
    });
  }

  Future<void> authorisePrescription(String prescriptionId) async {
    await _sb.from('prescriptions').update({
      'authorised': true,
      'authorised_at': DateTime.now().toIso8601String(),
    }).eq('id', prescriptionId);
  }

  Future<void> deletePrescription(String id) async {
    await _sb.from('prescriptions').delete().eq('id', id);
  }

  // ══════════════════════════════════════════
  //  LAB ORDERS
  // ══════════════════════════════════════════
  Future<List<LabOrder>> getLabOrders({String? patientId}) async {
    var query = _sb.from('lab_orders').select();
    if (patientId != null) query = query.eq('patient_id', patientId);
    final response = await query.order('ordered_at', ascending: false);
    return (response as List).map((l) => LabOrder.fromMap(l)).toList();
  }

  Future<void> orderLabTest({
    required String patientId,
    required String testName,
  }) async {
    await _sb.from('lab_orders').insert({
      'patient_id': patientId,
      'test_name': testName,
      'status': 'pending',
      'ordered_by': currentUserName,
      'ordered_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> dispatchLabOrders(List<String> labOrderIds) async {
    await _sb.from('lab_orders').update({
      'status': 'dispatched',
    }).inFilter('id', labOrderIds);
  }

  Future<void> deleteLabOrder(String id) async {
    await _sb.from('lab_orders').delete().eq('id', id);
  }

  // ══════════════════════════════════════════
  //  ROUND NOTES
  // ══════════════════════════════════════════
  Future<List<RoundNote>> getRoundNotes({String? patientId}) async {
    var query = _sb.from('round_notes').select();
    if (patientId != null) query = query.eq('patient_id', patientId);
    final response = await query.order('created_at', ascending: false);
    return (response as List).map((n) => RoundNote.fromMap(n)).toList();
  }

  Future<void> saveRoundNote({
    required String patientId,
    required String patientName,
    required String note,
  }) async {
    await _sb.from('round_notes').insert({
      'patient_id': patientId,
      'patient_name': patientName,
      'note': note,
      'author': currentUserName,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteRoundNote(String id) async {
    await _sb.from('round_notes').delete().eq('id', id);
  }
}
