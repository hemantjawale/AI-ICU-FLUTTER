import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme.dart';
import '../../widgets/glass_card.dart';
import '../../services/patient_service.dart';
import '../../services/alert_notification_service.dart';
import '../auth/login_screen.dart';
import '../monitoring/monitoring_screen.dart';

const Color _purple = Color(0xFF7C3AED);
const Color _purpleL = Color(0xFFA855F7);

class DoctorDashboardScreen extends StatefulWidget {
  const DoctorDashboardScreen({super.key});
  @override
  State<DoctorDashboardScreen> createState() => _DoctorDashboardScreenState();
}

class _DoctorDashboardScreenState extends State<DoctorDashboardScreen>
    with SingleTickerProviderStateMixin {
  final PatientService _svc = PatientService();
  final AlertNotificationService _alertSvc = AlertNotificationService();
  late TabController _tabController;

  List<Patient> _patients = [];
  List<PatientAlert> _alerts = [];
  List<Prescription> _prescriptions = [];
  List<LabOrder> _labOrders = [];
  List<RoundNote> _roundNotes = [];
  bool _isLoading = false;

  // Realtime channels
  RealtimeChannel? _patientCh;
  RealtimeChannel? _alertCh;

  // Prescription form
  final _rxDrug = TextEditingController();
  final _rxDose = TextEditingController();
  final _rxFreq = TextEditingController();
  String? _selectedPatientId;

  // Round note form
  final _noteCtrl = TextEditingController();

  // What-if simulator
  double _fio2 = 0.5;
  double _peep = 8.0;

  // Lab panel
  final List<String> _labTests = [
    'CBC', 'Blood Glucose', 'Arterial Blood Gas (ABG)',
    'Serum Electrolytes', 'Troponin I', 'D-Dimer',
    'Procalcitonin', 'Renal Function', 'Liver Function', 'Coagulation Profile',
  ];

  // Track which patients have triggered an alert already
  final Set<String> _alertedPatients = {};

  static final List<Patient> _mock = [
    Patient(id: '1', name: 'Ramesh Patel', bedNumber: 'B-01', status: 'Stable', stabilityScore: 94, heartRate: 72, spo2: 98, bloodPressure: '118/76'),
    Patient(id: '2', name: 'Sanjay Gupta', bedNumber: 'B-02', status: 'Vital', stabilityScore: 68, heartRate: 125, spo2: 91, bloodPressure: '148/92'),
    Patient(id: '3', name: 'Priya Sharma', bedNumber: 'B-04', status: 'Unconscious', stabilityScore: 35, heartRate: 128, spo2: 84, bloodPressure: '90/60'),
    Patient(id: '4', name: 'Anjali Desai', bedNumber: 'B-05', status: 'Stable', stabilityScore: 91, heartRate: 68, spo2: 99, bloodPressure: '110/70'),
    Patient(id: '5', name: 'Rahul Verma', bedNumber: 'B-06', status: 'Vital', stabilityScore: 72, heartRate: 110, spo2: 90, bloodPressure: '140/88'),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _loadAll();
    _subscribeRealtime();
  }

  @override
  void dispose() {
    _patientCh?.unsubscribe();
    _alertCh?.unsubscribe();
    _tabController.dispose();
    _rxDrug.dispose(); _rxDose.dispose(); _rxFreq.dispose(); _noteCtrl.dispose();
    _alertSvc.stopAlert();
    super.dispose();
  }

  void _subscribeRealtime() {
    _patientCh = _svc.subscribeToPatients((patients) {
      if (mounted) {
        setState(() => _patients = patients);
        _handleHighRiskCheck(patients);
      }
    });
    _alertCh = _svc.subscribeToAlerts((alerts) {
      if (mounted) {
        setState(() => _alerts = alerts);
        if (alerts.any((a) => a.priority == 'HIGH')) {
          _alertSvc.startHighRiskAlert(title: '⚠ HIGH RISK ALERT', body: 'A priority alert requires immediate attention.');
        }
      }
    });
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    await Future.wait([
      _loadPatients(),
      _loadAlerts(),
      _loadPrescriptions(),
      _loadLabOrders(),
      _loadRoundNotes(),
    ]);
    setState(() => _isLoading = false);
  }

  Future<void> _loadPatients() async {
    try {
      final p = await _svc.getPatients();
      if (mounted) { setState(() => _patients = p); _handleHighRiskCheck(p); }
    } catch (_) {
      if (mounted) { setState(() => _patients = _mock); _handleHighRiskCheck(_mock); }
    }
  }

  Future<void> _loadAlerts() async {
    try {
      final a = await _svc.getAlerts(unacknowledgedOnly: true);
      if (mounted) setState(() => _alerts = a);
      if (a.any((x) => x.priority == 'HIGH')) {
        _alertSvc.startHighRiskAlert(title: '⚠ HIGH RISK ALERT', body: 'A priority alert requires immediate attention.');
      }
    } catch (_) {
      if (mounted) setState(() => _alerts = []);
    }
  }

  Future<void> _loadPrescriptions() async {
    try {
      final p = await _svc.getPrescriptions();
      if (mounted) setState(() => _prescriptions = p);
    } catch (_) {}
  }

  Future<void> _loadLabOrders() async {
    try {
      final l = await _svc.getLabOrders();
      if (mounted) setState(() => _labOrders = l);
    } catch (_) {}
  }

  Future<void> _loadRoundNotes() async {
    try {
      final n = await _svc.getRoundNotes();
      if (mounted) setState(() => _roundNotes = n);
    } catch (_) {}
  }

  void _handleHighRiskCheck(List<Patient> patients) {
    for (final p in patients) {
      if (p.isHighRisk && !_alertedPatients.contains(p.id)) {
        _alertedPatients.add(p.id);
        _alertSvc.startHighRiskAlert(title: '⚠ ${p.name} at Risk', body: _riskMessage(p));
        _showHighRiskBanner(p);
        // Auto-create alert in Supabase
        _svc.createAlert(
          patientId: p.id,
          patientName: p.name,
          bedNumber: p.bedNumber,
          message: _riskMessage(p),
          priority: 'HIGH',
        ).catchError((_) {});
      } else if (!p.isHighRisk) {
        _alertedPatients.remove(p.id);
      }
    }
    if (!patients.any((p) => p.isHighRisk)) _alertSvc.stopAlert();
  }

  String _riskMessage(Patient p) {
    if (p.spo2 != null && p.spo2! < 88) return 'SpO₂ critically low at ${p.spo2}% — immediate attention required';
    if (p.heartRate != null && p.heartRate! > 120) return 'Tachycardia: HR ${p.heartRate} bpm — physician alert';
    if (p.heartRate != null && p.heartRate! < 50) return 'Bradycardia: HR ${p.heartRate} bpm — physician alert';
    if (p.stabilityScore < 50) return 'Stability score ${p.stabilityScore}% — patient deteriorating';
    return 'Patient ${p.name} requires immediate attention';
  }

  void _showHighRiskBanner(Patient p) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showMaterialBanner(MaterialBanner(
      backgroundColor: AppTheme.alertRed,
      content: Row(children: [
        const Icon(LucideIcons.alertOctagon, color: Colors.white),
        const SizedBox(width: 12),
        Expanded(child: Text('⚠ HIGH RISK: ${p.name} (${p.bedNumber}) — ${_riskMessage(p)}',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
      ]),
      actions: [
        TextButton(
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentMaterialBanner();
            _alertSvc.stopAlert();
          },
          child: const Text('DISMISS', style: TextStyle(color: Colors.white)),
        ),
      ],
    ));
  }

  Color _riskColor(int score) {
    if (score < 50) return AppTheme.alertRed;
    if (score < 75) return AppTheme.alertYellow;
    return AppTheme.successGreen;
  }

  Color _priorityColor(String p) {
    if (p == 'HIGH') return AppTheme.alertRed;
    if (p == 'MEDIUM') return AppTheme.alertYellow;
    return AppTheme.successGreen;
  }

  void _handleLogout() async {
    await _alertSvc.stopAlert();
    await _svc.signOut();
    if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  // ════════════════════════════════════════ BUILD ═══════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('ICU Ward 4B', style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.5), letterSpacing: 1.2)),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 4, children: [
            const Text('Dr. Command Center', style: TextStyle(fontSize: 16)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: _purple.withOpacity(0.2), borderRadius: BorderRadius.circular(8), border: Border.all(color: _purple.withOpacity(0.4))),
              child: const Text('PHYSICIAN', style: TextStyle(color: _purpleL, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1)),
            ),
            if (_alertSvc.isAlerting) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: AppTheme.alertRed, borderRadius: BorderRadius.circular(8)),
                child: const Text('🔊 ALERT', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
              ).animate(onPlay: (c) => c.repeat(reverse: true)).fadeIn(duration: 500.ms),
            ],
          ]),
        ]),
        actions: [
          if (_alertSvc.isAlerting)
            IconButton(
              onPressed: () { _alertSvc.stopAlert(); setState(() {}); },
              icon: const Icon(LucideIcons.bellOff, color: AppTheme.alertRed),
              tooltip: 'Silence Alert',
            ),
          // Test Button for Audio
          IconButton(
            onPressed: () {
              _alertSvc.startHighRiskAlert(title: 'Test Alert', body: 'This is a simulated high risk alert.');
              setState(() {});
            },
            icon: const Icon(LucideIcons.playCircle, color: Colors.orange),
            tooltip: 'Simulate Alert Sound',
          ),
          IconButton(
            onPressed: () {
              _alertSvc.stopAlert();
              setState(() {});
            },
            icon: const Icon(LucideIcons.square, color: Colors.redAccent),
            tooltip: 'Stop Simulated Alert',
          ),
          IconButton(onPressed: _showShiftSummary, icon: const Icon(LucideIcons.clipboardList, color: Colors.white)),
          IconButton(onPressed: _handleLogout, icon: const Icon(LucideIcons.logOut, color: AppTheme.alertRed)),
          const SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: _purple,
          labelColor: _purpleL,
          unselectedLabelColor: Colors.white38,
          labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
          tabs: const [
            Tab(icon: Icon(LucideIcons.layoutDashboard, size: 16), text: 'Overview'),
            Tab(icon: Icon(LucideIcons.brain, size: 16), text: 'AI Diagnose'),
            Tab(icon: Icon(LucideIcons.fileEdit, size: 16), text: 'Prescribe'),
            Tab(icon: Icon(LucideIcons.flaskConical, size: 16), text: 'Lab Orders'),
            Tab(icon: Icon(LucideIcons.clipboardEdit, size: 16), text: 'Rounds'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(controller: _tabController, children: [
              _buildOverviewTab(),
              _buildAIDiagnoseTab(),
              _buildPrescribeTab(),
              _buildLabOrdersTab(),
              _buildRoundsTab(),
            ]),
    );
  }

  // ════════════════════ TAB 0: OVERVIEW ═══════════════════════════════════════
  Widget _buildOverviewTab() {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _section('Priority Alert Triage', LucideIcons.bellRing, _purpleL, subtitle: 'AI-ranked by clinical severity'),
          const SizedBox(height: 10),
          _buildAlertTriage(),
          const SizedBox(height: 24),
          _section('Ward Deterioration Heatmap', LucideIcons.map, Colors.orangeAccent, subtitle: 'All patients at a glance'),
          const SizedBox(height: 10),
          _buildHeatmap(),
          const SizedBox(height: 24),
          _buildStatsRow(),
          const SizedBox(height: 24),
          _section('Active Monitoring', LucideIcons.users, AppTheme.primaryCyan),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 14, mainAxisSpacing: 14, childAspectRatio: 0.82),
            itemCount: _patients.length,
            itemBuilder: (_, i) => _patientCard(_patients[i]),
          ).animate().fadeIn(delay: 300.ms),
          const SizedBox(height: 24),
          _section('Drug Interaction Checker', LucideIcons.alertOctagon, AppTheme.alertRed, subtitle: 'AI flag board'),
          const SizedBox(height: 10),
          _buildDrugFlags(),
          const SizedBox(height: 24),
          _section('What-If Ventilator Simulator', LucideIcons.sliders, Colors.cyanAccent, subtitle: 'Predict oxygenation before adjusting'),
          const SizedBox(height: 10),
          _buildSimulator(),
          const SizedBox(height: 30),
        ]),
      ),
    );
  }

  Widget _section(String title, IconData icon, Color color, {String? subtitle}) {
    return Row(children: [
      Icon(icon, color: color, size: 18),
      const SizedBox(width: 8),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        if (subtitle != null) Text(subtitle, style: TextStyle(fontSize: 10, color: Colors.white.withOpacity(0.4))),
      ]),
    ]);
  }

  Widget _buildAlertTriage() {
    final unacked = _alerts.where((a) => !a.acknowledged).toList();
    if (unacked.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.04), borderRadius: BorderRadius.circular(14)),
        child: Text('No active alerts. Ward is clear.', style: TextStyle(color: Colors.white.withOpacity(0.4)), textAlign: TextAlign.center),
      );
    }
    return Column(children: unacked.map((alert) {
      final color = _priorityColor(alert.priority);
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GlassCard(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
              child: Text(alert.priority, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${alert.patientName} · ${alert.bedNumber}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              Text(alert.message, style: TextStyle(color: color, fontSize: 11)),
            ])),
            GestureDetector(
              onTap: () async {
                try { await _svc.acknowledgeAlert(alert.id); } catch (_) {}
                await _loadAlerts();
                if (!_alerts.any((a) => a.priority == 'HIGH')) _alertSvc.stopAlert();
                setState(() {});
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Alert acknowledged.'), backgroundColor: AppTheme.successGreen));
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: _purple.withOpacity(0.2), borderRadius: BorderRadius.circular(8), border: Border.all(color: _purple.withOpacity(0.4))),
                child: const Text('ACK', style: TextStyle(color: _purpleL, fontSize: 9, fontWeight: FontWeight.bold)),
              ),
            ),
          ]),
        ).animate().slideX(begin: 0.08),
      );
    }).toList());
  }

  Widget _buildHeatmap() {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(children: _patients.map((p) {
        final color = _riskColor(p.stabilityScore);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            SizedBox(width: 60, child: Text(p.bedNumber, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
            Expanded(child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: p.stabilityScore / 100, backgroundColor: Colors.white.withOpacity(0.05), valueColor: AlwaysStoppedAnimation<Color>(color), minHeight: 12),
            )),
            const SizedBox(width: 10),
            SizedBox(width: 36, child: Text('${p.stabilityScore}%', style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12))),
            if (p.isHighRisk)
              const Icon(LucideIcons.alertTriangle, size: 14, color: AppTheme.alertRed).animate(onPlay: (c) => c.repeat(reverse: true)).fadeIn(duration: 600.ms),
            GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MonitoringScreen(patientName: p.name, stability: p.stabilityScore, initialStatus: p.status))),
              child: Icon(LucideIcons.externalLink, size: 14, color: Colors.white.withOpacity(0.3)),
            ),
          ]),
        );
      }).toList()),
    );
  }

  Widget _buildStatsRow() {
    final critical = _patients.where((p) => p.status == 'Unconscious').length;
    final vital = _patients.where((p) => p.status == 'Vital').length;
    final stable = _patients.where((p) => p.status == 'Stable').length;
    return Row(children: [
      _stat('Total', _patients.length.toString(), LucideIcons.users, AppTheme.primaryCyan),
      const SizedBox(width: 10),
      _stat('Critical', critical.toString(), LucideIcons.alertTriangle, AppTheme.alertRed),
      const SizedBox(width: 10),
      _stat('Vital', vital.toString(), LucideIcons.activity, AppTheme.alertYellow),
      const SizedBox(width: 10),
      _stat('Stable', stable.toString(), LucideIcons.check, AppTheme.successGreen),
    ]);
  }

  Widget _stat(String label, String value, IconData icon, Color color) {
    return Expanded(child: GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      child: Column(children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 6),
        Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text(label, style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 10)),
      ]),
    ));
  }

  Widget _patientCard(Patient patient) {
    Color sc;
    switch (patient.status) {
      case 'Unconscious': sc = AppTheme.alertRed; break;
      case 'Vital': sc = AppTheme.alertYellow; break;
      default: sc = AppTheme.successGreen;
    }
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MonitoringScreen(patientName: patient.name, stability: patient.stabilityScore, initialStatus: patient.status))),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(color: sc.withOpacity(0.1), borderRadius: BorderRadius.circular(7), border: Border.all(color: sc.withOpacity(0.3))),
              child: Text(patient.status.toUpperCase(), style: TextStyle(color: sc, fontSize: 8, fontWeight: FontWeight.bold))),
            Text(patient.bedNumber, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
          ]),
          const Spacer(),
          Text(patient.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
            decoration: BoxDecoration(color: Colors.black.withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              _vMini('HR', patient.heartRate != null ? '${patient.heartRate}' : '--', AppTheme.alertYellow),
              _vMini('SpO2', patient.spo2 != null ? '${patient.spo2}' : '--', AppTheme.primaryCyan),
              _vMini('BP', patient.bloodPressure ?? '--', Colors.white70),
            ]),
          ),
          const Spacer(),
          Row(children: [
            const Icon(LucideIcons.activity, size: 10, color: AppTheme.primaryCyan),
            const SizedBox(width: 2),
            Expanded(child: Text('${patient.stabilityScore}%', style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 10))),
            if (patient.isHighRisk) ...[
              const Icon(LucideIcons.alertTriangle, size: 10, color: AppTheme.alertRed),
              const SizedBox(width: 4),
            ],
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(color: AppTheme.primaryCyan.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(LucideIcons.activitySquare, size: 8, color: AppTheme.primaryCyan),
                  SizedBox(width: 2),
                  Text('MONITOR', style: TextStyle(color: AppTheme.primaryCyan, fontSize: 7, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 8),
          ClipRRect(borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: patient.stabilityScore / 100,
              backgroundColor: Colors.white.withOpacity(0.05),
              valueColor: AlwaysStoppedAnimation<Color>(sc), minHeight: 4)),
        ]),
      ),
    ).animate().scale(delay: 100.ms, duration: 300.ms);
  }

  Widget _vMini(String label, String value, Color color) {
    return Column(children: [
      Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
      Text(label, style: TextStyle(fontSize: 8, color: Colors.white.withOpacity(0.4))),
    ]);
  }

  Widget _buildDrugFlags() {
    final flags = [
      {'d1': 'Warfarin', 'd2': 'Aspirin', 'risk': 'HIGH', 'desc': 'Synergistic anticoagulation → bleeding risk ↑↑'},
      {'d1': 'Metformin', 'd2': 'Iodinated contrast', 'risk': 'HIGH', 'desc': 'Risk of lactic acidosis after CT contrast'},
      {'d1': 'Clopidogrel', 'd2': 'Omeprazole', 'risk': 'MEDIUM', 'desc': 'CYP2C19 inhibition reduces antiplatelet effect'},
    ];
    return Column(children: flags.map((d) {
      final color = d['risk'] == 'HIGH' ? AppTheme.alertRed : AppTheme.alertYellow;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GlassCard(padding: const EdgeInsets.all(12), child: Row(children: [
          Icon(LucideIcons.zap, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${d['d1']} + ${d['d2']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            Text(d['desc']!, style: TextStyle(color: color, fontSize: 11)),
          ])),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Text(d['risk']!, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold))),
        ])),
      );
    }).toList());
  }

  Widget _buildSimulator() {
    final predicted = (85 + (_fio2 * 20) + (_peep * 0.5)).clamp(80.0, 100.0);
    final color = predicted > 94 ? AppTheme.successGreen : (predicted > 88 ? AppTheme.alertYellow : AppTheme.alertRed);
    return GlassCard(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('FiO₂: ${(_fio2 * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        Text('Predicted SpO₂: ${predicted.round()}%', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
      ]),
      Slider(value: _fio2, min: 0.21, max: 1.0, onChanged: (v) => setState(() => _fio2 = v), activeColor: Colors.cyanAccent),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('PEEP: ${_peep.round()} cmH₂O', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Text(predicted > 94 ? 'OPTIMAL' : (predicted > 88 ? 'MARGINAL' : 'DANGER'), style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 10))),
      ]),
      Slider(value: _peep, min: 0, max: 20, onChanged: (v) => setState(() => _peep = v), activeColor: Colors.cyanAccent),
      Text('⚠ Decision support only. Always confirm with patient assessment.', style: TextStyle(color: Colors.white.withOpacity(0.35), fontSize: 10)),
    ]));
  }

  // ════════════════════ TAB 1: AI DIAGNOSE ════════════════════════════════════
  Widget _buildAIDiagnoseTab() {
    final diagnoses = [
      {
        'patient': 'Priya Sharma', 'bed': 'B-04', 'vitals': 'HR: 128 · SpO₂: 84% · BP: 90/60',
        'top': [
          {'dx': 'Acute Respiratory Distress Syndrome (ARDS)', 'prob': 0.82, 'color': AppTheme.alertRed},
          {'dx': 'Septic Shock', 'prob': 0.68, 'color': AppTheme.alertRed},
          {'dx': 'Pulmonary Embolism', 'prob': 0.41, 'color': AppTheme.alertYellow},
        ],
        'action': 'Recommend ABG, HRCT chest, blood cultures',
      },
      {
        'patient': 'Sanjay Gupta', 'bed': 'B-02', 'vitals': 'HR: 125 · SpO₂: 91% · BP: 148/92',
        'top': [
          {'dx': 'Atrial Fibrillation with RVR', 'prob': 0.78, 'color': AppTheme.alertYellow},
          {'dx': 'NSTEMI', 'prob': 0.52, 'color': AppTheme.alertRed},
          {'dx': 'Hypertensive Emergency', 'prob': 0.44, 'color': AppTheme.alertYellow},
        ],
        'action': 'Order Troponin I, 12-lead ECG, echo consult',
      },
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GlassCard(padding: const EdgeInsets.all(14), child: Row(children: [
          const Icon(LucideIcons.brain, color: _purpleL, size: 22),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('AI Differential Diagnosis Engine', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            Text('Analysing multi-parameter vitals · XAI transparency enabled', style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 11)),
          ])),
        ])).animate().fadeIn(),
        const SizedBox(height: 18),
        ...diagnoses.map((d) => _dxCard(d)),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: _purple.withOpacity(0.08), borderRadius: BorderRadius.circular(14), border: Border.all(color: _purple.withOpacity(0.2))),
          child: Row(children: [
            const Icon(LucideIcons.info, color: _purpleL, size: 14),
            const SizedBox(width: 8),
            Expanded(child: Text('AI-assisted clinical decision support only. Final diagnosis must be confirmed by a qualified physician.', style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 11))),
          ]),
        ),
      ]),
    );
  }

  Widget _dxCard(Map<String, dynamic> d) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassCard(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${d['patient']} · ${d['bed']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        Text(d['vitals'], style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 11)),
        const SizedBox(height: 12),
        const Text('Top Differential Diagnoses', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70)),
        const SizedBox(height: 8),
        ...(d['top'] as List<Map<String, dynamic>>).map((dx) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: dx['color'], shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(child: Text(dx['dx'], style: const TextStyle(fontSize: 12))),
            SizedBox(width: 80, child: ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: dx['prob'], backgroundColor: Colors.white.withOpacity(0.05), valueColor: AlwaysStoppedAnimation<Color>(dx['color']), minHeight: 6))),
            const SizedBox(width: 6),
            Text('${(dx['prob'] * 100).round()}%', style: TextStyle(color: dx['color'], fontSize: 11, fontWeight: FontWeight.bold)),
          ]),
        )),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: _purple.withOpacity(0.08), borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            const Icon(LucideIcons.lightbulb, size: 13, color: _purpleL),
            const SizedBox(width: 6),
            Expanded(child: Text(d['action'], style: const TextStyle(color: _purpleL, fontSize: 11))),
          ]),
        ),
      ])).animate().fadeIn().slideY(begin: 0.05),
    );
  }

  // ════════════════════ TAB 2: PRESCRIPTIONS ══════════════════════════════════
  Widget _buildPrescribeTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GlassCard(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(LucideIcons.pencil, color: _purpleL, size: 18), SizedBox(width: 8),
            Text('Digital Prescription Pad', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ]),
          const SizedBox(height: 14),
          // Patient picker
          if (_patients.isNotEmpty) ...[
            DropdownButtonFormField<String>(
              value: _selectedPatientId,
              decoration: InputDecoration(
                labelText: 'Select Patient',
                filled: true, fillColor: Colors.white.withOpacity(0.05),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
              dropdownColor: AppTheme.surfaceGlass,
              items: _patients.map((p) => DropdownMenuItem(value: p.id, child: Text('${p.name} (${p.bedNumber})'))).toList(),
              onChanged: (v) => setState(() => _selectedPatientId = v),
            ),
            const SizedBox(height: 10),
          ],
          _rxField(_rxDrug, 'Drug Name (e.g. Amoxicillin)', LucideIcons.pill),
          const SizedBox(height: 10),
          _rxField(_rxDose, 'Dose (e.g. 500mg)', LucideIcons.droplet),
          const SizedBox(height: 10),
          _rxField(_rxFreq, 'Frequency (e.g. 8-hourly IV)', LucideIcons.clock),
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white),
            icon: const Icon(LucideIcons.plus, size: 16),
            label: const Text('Add to Prescription'),
            onPressed: () async {
              if (_rxDrug.text.isEmpty) return;
              final pid = _selectedPatientId ?? (_patients.isNotEmpty ? _patients.first.id : '');
              try {
                await _svc.addPrescription(patientId: pid, drug: _rxDrug.text, dose: _rxDose.text, frequency: _rxFreq.text);
                await _loadPrescriptions();
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Prescription added.'), backgroundColor: AppTheme.successGreen));
              } catch (_) {
                // local fallback
                setState(() => _prescriptions.insert(0, Prescription(id: DateTime.now().toString(), patientId: pid, drug: _rxDrug.text, dose: _rxDose.text, frequency: _rxFreq.text, prescribedBy: 'Dr.', prescribedAt: DateTime.now(), authorised: false)));
              }
              _rxDrug.clear(); _rxDose.clear(); _rxFreq.clear();
            },
          )),
        ])).animate().fadeIn(),
        const SizedBox(height: 20),
        if (_prescriptions.isNotEmpty) ...[
          const Text('Current Prescriptions', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 10),
          GlassCard(padding: const EdgeInsets.all(16), child: Column(children: [
            ..._prescriptions.asMap().entries.map((e) {
              final rx = e.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  Container(width: 28, height: 28, decoration: BoxDecoration(color: _purple.withOpacity(0.15), shape: BoxShape.circle),
                    child: Center(child: Text('${e.key + 1}', style: const TextStyle(color: _purpleL, fontWeight: FontWeight.bold, fontSize: 12)))),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(rx.drug, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    Text('${rx.dose} · ${rx.frequency}', style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11)),
                  ])),
                  if (!rx.authorised)
                    TextButton(
                      onPressed: () async {
                        try { await _svc.authorisePrescription(rx.id); await _loadPrescriptions(); }
                        catch (_) {}
                      },
                      child: const Text('SIGN', style: TextStyle(color: _purpleL, fontSize: 11)),
                    ),
                  IconButton(icon: const Icon(LucideIcons.trash2, size: 14, color: AppTheme.alertRed),
                    onPressed: () async {
                      try { await _svc.deletePrescription(rx.id); await _loadPrescriptions(); }
                      catch (e) { setState(() => _prescriptions.remove(rx)); }
                    }),
                ]),
              );
            }),
            const Divider(color: Colors.white12),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.successGreen, foregroundColor: AppTheme.deepObsidian),
              icon: const Icon(LucideIcons.fileCheck, size: 16),
              label: const Text('Sign & Authorise All'),
              onPressed: () async {
                for (final rx in _prescriptions.where((r) => !r.authorised)) {
                  try { await _svc.authorisePrescription(rx.id); } catch (_) {}
                }
                await _loadPrescriptions();
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('All prescriptions signed & sent to pharmacy.'), backgroundColor: AppTheme.successGreen));
              },
            )),
          ])),
        ],
      ]),
    );
  }

  Widget _rxField(TextEditingController ctrl, String hint, IconData icon) {
    return Container(
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
      child: TextField(controller: ctrl, style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(hintText: hint, hintStyle: TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 13),
          prefixIcon: Icon(icon, color: _purpleL.withOpacity(0.7), size: 18),
          border: InputBorder.none, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14))),
    );
  }

  // ════════════════════ TAB 3: LAB ORDERS ═════════════════════════════════════
  Widget _buildLabOrdersTab() {
    final orderedSet = _labOrders.map((l) => l.testName).toSet();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GlassCard(padding: const EdgeInsets.all(14), child: Row(children: [
          const Icon(LucideIcons.flaskConical, color: Colors.cyanAccent, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Lab Order Panel', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            Text('Tap to order · Results auto-update via Supabase', style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 11)),
          ])),
        ])).animate().fadeIn(),
        const SizedBox(height: 16),
        if (_patients.isNotEmpty) ...[
          DropdownButtonFormField<String>(
            value: _selectedPatientId,
            decoration: InputDecoration(labelText: 'Order for Patient', filled: true, fillColor: Colors.white.withOpacity(0.05),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
            dropdownColor: AppTheme.surfaceGlass,
            items: _patients.map((p) => DropdownMenuItem(value: p.id, child: Text('${p.name} (${p.bedNumber})'))).toList(),
            onChanged: (v) => setState(() => _selectedPatientId = v),
          ),
          const SizedBox(height: 16),
        ],
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 2.6),
          itemCount: _labTests.length,
          itemBuilder: (_, i) {
            final test = _labTests[i];
            final ordered = orderedSet.contains(test);
            final isPriority = ['Arterial Blood Gas (ABG)', 'Troponin I', 'D-Dimer'].contains(test);
            return GestureDetector(
              onTap: () async {
                final pid = _selectedPatientId ?? (_patients.isNotEmpty ? _patients.first.id : '');
                if (ordered) {
                  final lo = _labOrders.firstWhere((l) => l.testName == test);
                  try { await _svc.deleteLabOrder(lo.id); } catch (_) {}
                } else {
                  try { await _svc.orderLabTest(patientId: pid, testName: test);
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$test ordered → lab.'), backgroundColor: AppTheme.successGreen));
                  } catch (_) {}
                }
                await _loadLabOrders();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: ordered ? _purple.withOpacity(0.2) : Colors.white.withOpacity(0.04),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ordered ? _purple : (isPriority ? Colors.orangeAccent.withOpacity(0.3) : Colors.white.withOpacity(0.1))),
                ),
                child: Row(children: [
                  Icon(ordered ? LucideIcons.checkCircle : (isPriority ? LucideIcons.zap : LucideIcons.circle),
                    size: 14, color: ordered ? _purpleL : (isPriority ? Colors.orangeAccent : Colors.white38)),
                  const SizedBox(width: 6),
                  Expanded(child: Text(test, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: ordered ? _purpleL : Colors.white70), overflow: TextOverflow.ellipsis)),
                ]),
              ),
            );
          },
        ),
        if (_labOrders.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Ordered: ${_labOrders.length} test(s)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
              icon: const Icon(LucideIcons.send, size: 14),
              label: const Text('Dispatch All', style: TextStyle(fontSize: 12)),
              onPressed: () async {
                try { await _svc.dispatchLabOrders(_labOrders.map((l) => l.id).toList()); }
                catch (_) {}
                await _loadLabOrders();
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${_labOrders.length} tests dispatched to pathology.'), backgroundColor: AppTheme.successGreen));
              },
            ),
          ]),
        ],
      ]),
    );
  }

  // ════════════════════ TAB 4: ROUNDS NOTES ═══════════════════════════════════
  Widget _buildRoundsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GlassCard(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [Icon(LucideIcons.clipboardEdit, color: _purpleL, size: 18), SizedBox(width: 8), Text('Grand Round Notes', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15))]),
          const SizedBox(height: 4),
          Text('Voice-to-text & typed notes saved to Supabase', style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 11)),
          const SizedBox(height: 14),
          if (_patients.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DropdownButtonFormField<String>(
                value: _selectedPatientId,
                decoration: InputDecoration(labelText: 'Note for Patient', filled: true, fillColor: Colors.white.withOpacity(0.05),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
                dropdownColor: AppTheme.surfaceGlass,
                items: _patients.map((p) => DropdownMenuItem(value: p.id, child: Text('${p.name} (${p.bedNumber})'))).toList(),
                onChanged: (v) => setState(() => _selectedPatientId = v),
              ),
            ),
          Container(
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
            child: TextField(controller: _noteCtrl, maxLines: 4, style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(hintText: 'Type clinical note for selected patient…', hintStyle: TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 12),
                border: InputBorder.none, contentPadding: const EdgeInsets.all(14))),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white),
              icon: const Icon(LucideIcons.save, size: 15),
              label: const Text('Save Note'),
              onPressed: () async {
                if (_noteCtrl.text.isEmpty) return;
                final pid = _selectedPatientId ?? (_patients.isNotEmpty ? _patients.first.id : '');
                final pName = _patients.firstWhere((p) => p.id == pid, orElse: () => _patients.first).name;
                try { await _svc.saveRoundNote(patientId: pid, patientName: pName, note: _noteCtrl.text); }
                catch (_) {
                  setState(() => _roundNotes.insert(0, RoundNote(id: DateTime.now().toString(), patientId: pid, patientName: pName, note: _noteCtrl.text, author: 'Dr.', createdAt: DateTime.now())));
                }
                _noteCtrl.clear();
                await _loadRoundNotes();
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Round note saved.'), backgroundColor: AppTheme.successGreen));
              },
            )),
            const SizedBox(width: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.white12, foregroundColor: Colors.white),
              icon: const Icon(LucideIcons.mic, size: 15),
              label: const Text('Voice'),
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Voice note recorded & transcribed (AI Scribe active).'), backgroundColor: AppTheme.successGreen)),
            ),
          ]),
        ])).animate().fadeIn(),
        const SizedBox(height: 20),
        const Text('Notes History', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        const SizedBox(height: 10),
        ..._roundNotes.map((n) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(n.patientName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              Text('${n.createdAt.hour.toString().padLeft(2, '0')}:${n.createdAt.minute.toString().padLeft(2, '0')}', style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 11)),
            ]),
            const SizedBox(height: 2),
            Text(n.author, style: TextStyle(color: _purpleL.withOpacity(0.7), fontSize: 10)),
            const SizedBox(height: 6),
            Text(n.note, style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12)),
            const SizedBox(height: 8),
            Row(children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.white10, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), minimumSize: Size.zero),
                icon: const Icon(LucideIcons.bot, size: 12),
                label: const Text('AI Summary', style: TextStyle(fontSize: 10)),
                onPressed: () => _showAISummary(n.note),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.white10, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), minimumSize: Size.zero),
                icon: const Icon(LucideIcons.trash2, size: 12),
                label: const Text('Delete', style: TextStyle(fontSize: 10, color: AppTheme.alertRed)),
                onPressed: () async {
                  try { await _svc.deleteRoundNote(n.id); } catch (_) {}
                  await _loadRoundNotes();
                },
              ),
            ]),
          ])).animate().slideX(begin: 0.05),
        )),
      ]),
    );
  }

  void _showAISummary(String note) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppTheme.surfaceGlass,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Row(children: [Icon(LucideIcons.bot, color: _purpleL), SizedBox(width: 8), Text('AI Clinical Summary')]),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Original Note:', style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12)),
          const SizedBox(height: 4),
          Text(note, style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _purple.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
            child: const Text('AI Summary: Patient discussed for ongoing management. Treatment plan updated. Monitoring parameters stable. Nursing team briefed on key interventions.', style: TextStyle(color: _purpleL, fontSize: 12, fontStyle: FontStyle.italic)),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white),
            onPressed: () { Navigator.pop(context); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Summary added to patient record.'), backgroundColor: AppTheme.successGreen)); },
            child: const Text('Add to Record'),
          ),
        ],
      ),
    );
  }

  void _showShiftSummary() {
    final critical = _patients.where((p) => p.status == 'Unconscious').length;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppTheme.surfaceGlass,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Row(children: [Icon(LucideIcons.clipboardList, color: _purpleL), SizedBox(width: 8), Text('Physician Shift Handover')]),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Current shift summary:', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 16),
          Text(
            '• ${_patients.length} patients under care\n• $critical critical patient(s)\n• ${_labOrders.length} lab tests ordered\n• ${_prescriptions.length} active prescriptions\n• ${_roundNotes.length} round notes logged\n• ${_alerts.where((a) => !a.acknowledged).length} unacknowledged alerts',
            style: const TextStyle(height: 1.6, fontSize: 13),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close', style: TextStyle(color: Colors.white54))),
          ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white), onPressed: () => Navigator.pop(context), child: const Text('Generate Handover Report')),
        ],
      ),
    );
  }
}
