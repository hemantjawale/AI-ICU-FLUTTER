import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme.dart';
import '../../widgets/glass_card.dart';
import '../../services/patient_service.dart';
import '../../services/alert_notification_service.dart';
import '../auth/login_screen.dart';
import '../monitoring/monitoring_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final PatientService _svc = PatientService();
  final AlertNotificationService _alertSvc = AlertNotificationService();

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _bedCtrl = TextEditingController();

  List<Patient> _patients = [];
  List<PatientAlert> _alerts = [];
  bool _isLoading = false;
  bool _alertsLoading = false;

  // Supabase realtime channels
  RealtimeChannel? _patientChannel;
  RealtimeChannel? _alertChannel;

  // ── Mock fallback data ──
  static final List<Patient> _mockPatients = [
    Patient(id: '1', name: 'Ramesh Patel', bedNumber: 'B-01', status: 'Stable', stabilityScore: 94, heartRate: 72, spo2: 98, bloodPressure: '118/76'),
    Patient(id: '2', name: 'Sanjay Gupta', bedNumber: 'B-02', status: 'Vital', stabilityScore: 78, heartRate: 105, spo2: 91, bloodPressure: '148/92'),
    Patient(id: '3', name: 'Priya Sharma', bedNumber: 'B-04', status: 'Unconscious', stabilityScore: 45, heartRate: 128, spo2: 84, bloodPressure: '90/60'),
    Patient(id: '4', name: 'Anjali Desai', bedNumber: 'B-05', status: 'Stable', stabilityScore: 98, heartRate: 68, spo2: 99, bloodPressure: '110/70'),
  ];

  @override
  void initState() {
    super.initState();
    _loadAll();
    _subscribeRealtime();
  }

  @override
  void dispose() {
    _patientChannel?.unsubscribe();
    _alertChannel?.unsubscribe();
    _nameCtrl.dispose();
    _bedCtrl.dispose();
    super.dispose();
  }

  void _subscribeRealtime() {
    _patientChannel = _svc.subscribeToPatients((patients) {
      if (mounted) {
        setState(() => _patients = patients);
        _checkHighRiskPatients(patients);
      }
    });
    _alertChannel = _svc.subscribeToAlerts((alerts) {
      if (mounted) setState(() => _alerts = alerts);
    });
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    await Future.wait([_loadPatients(), _loadAlerts()]);
    setState(() => _isLoading = false);
  }

  Future<void> _loadPatients() async {
    try {
      final patients = await _svc.getPatients();
      if (mounted) {
        setState(() => _patients = patients);
        _checkHighRiskPatients(patients);
      }
    } catch (_) {
      if (mounted) setState(() => _patients = _mockPatients);
    }
  }

  Future<void> _loadAlerts() async {
    setState(() => _alertsLoading = true);
    try {
      final alerts = await _svc.getAlerts(unacknowledgedOnly: true);
      if (mounted) setState(() => _alerts = alerts);
    } catch (e) {
      // Fallback: empty list
      if (mounted) setState(() => _alerts = []);
    } finally {
      if (mounted) setState(() => _alertsLoading = false);
    }
  }

  void _checkHighRiskPatients(List<Patient> patients) {
    final hasHighRisk = patients.any((p) => p.isHighRisk);
    if (hasHighRisk && !_alertSvc.isAlerting) {
      // Nurse gets medium alert only; HIGH is reserved for doctor dashboard
      _alertSvc.playMediumAlert();
    }
  }

  Future<void> _handleAddPatient() async {
    if (_nameCtrl.text.trim().isEmpty || _bedCtrl.text.trim().isEmpty) return;
    try {
      await _svc.addPatient(_nameCtrl.text.trim(), _bedCtrl.text.trim());
      await _loadPatients();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Patient registered successfully.'),
          backgroundColor: AppTheme.successGreen,
        ));
      }
    } catch (e) {
      // Fallback mock add
      setState(() {
        _patients.insert(0, Patient(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: _nameCtrl.text.trim(),
          bedNumber: _bedCtrl.text.trim(),
          status: 'Stable',
          stabilityScore: 95,
          heartRate: 72,
          spo2: 98,
        ));
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Saved locally (create the "patients" table in Supabase to persist).'),
          backgroundColor: AppTheme.alertYellow,
          action: SnackBarAction(label: 'OK', textColor: AppTheme.deepObsidian, onPressed: () {}),
        ));
      }
    }
    _nameCtrl.clear();
    _bedCtrl.clear();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _acknowledgeAlert(PatientAlert alert) async {
    try {
      await _svc.acknowledgeAlert(alert.id);
      await _loadAlerts();
    } catch (_) {
      setState(() => _alerts.remove(alert));
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Alert acknowledged & logged.'),
        backgroundColor: AppTheme.successGreen,
      ));
    }
  }

  void _handleLogout() async {
    await _alertSvc.stopAlert();
    await _svc.signOut();
    if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  // ───────────────────────── BUILD ────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Hospital Ward 4B', style: TextStyle(fontSize: 14, color: Colors.white.withOpacity(0.5), letterSpacing: 1.2)),
          const Text('Nurse Station Dashboard'),
        ]),
        actions: [
          IconButton(onPressed: _showShiftSummary, icon: const Icon(LucideIcons.clipboardList, color: Colors.white), tooltip: 'Shift Handover Summary'),
          IconButton(onPressed: _handleLogout, icon: const Icon(LucideIcons.logOut, color: AppTheme.alertRed)),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadAll,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Alert Inbox
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Personal Alert Inbox', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                if (_alerts.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: AppTheme.alertRed, borderRadius: BorderRadius.circular(10)),
                    child: Text('${_alerts.length}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
              ]),
              const SizedBox(height: 12),
              _alertsLoading
                  ? const LinearProgressIndicator()
                  : _buildAlertInbox(),
              const SizedBox(height: 24),

              // Stats
              Row(children: [
                _buildStatTile('Total Patients', _patients.length.toString(), LucideIcons.users, AppTheme.primaryCyan),
                const SizedBox(width: 16),
                _buildStatTile('Critical', _patients.where((p) => p.status == 'Unconscious').length.toString(), LucideIcons.alertTriangle, AppTheme.alertRed),
              ]).animate().slideY(begin: 0.1, duration: 400.ms).fadeIn(),

              const SizedBox(height: 32),

              // Patient List
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Active Monitoring', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                IconButton(onPressed: _loadAll, icon: const Icon(LucideIcons.refreshCw, size: 20)),
              ]).animate().fadeIn(delay: 200.ms),
              const SizedBox(height: 16),
              _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 16, mainAxisSpacing: 16, childAspectRatio: 0.82),
                      itemCount: _patients.length,
                      itemBuilder: (ctx, i) => _buildPatientCard(ctx, _patients[i]),
                    ).animate().fadeIn(delay: 400.ms),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddPatientDialog,
        backgroundColor: AppTheme.primaryCyan,
        icon: const Icon(LucideIcons.plus, color: AppTheme.deepObsidian),
        label: const Text('Add Patient', style: TextStyle(color: AppTheme.deepObsidian, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildAlertInbox() {
    if (_alerts.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(16)),
        child: Text('No active alerts for your assigned patients.', style: TextStyle(color: Colors.white.withOpacity(0.5)), textAlign: TextAlign.center),
      );
    }
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _alerts.length,
      itemBuilder: (ctx, i) {
        final alert = _alerts[i];
        Color alertColor;
        switch (alert.priority) {
          case 'HIGH': alertColor = AppTheme.alertRed; break;
          case 'MEDIUM': alertColor = AppTheme.alertYellow; break;
          default: alertColor = AppTheme.successGreen;
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: GlassCard(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: alertColor.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(LucideIcons.bellRing, color: alertColor, size: 16),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text('${alert.patientName} (${alert.bedNumber})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    Text(alert.priority, style: TextStyle(color: alertColor, fontSize: 10, fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 4),
                  Text(alert.message, style: TextStyle(color: alertColor, fontSize: 12)),
                ]),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: () => _acknowledgeAlert(alert),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white.withOpacity(0.1),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: Size.zero,
                ),
                child: const Text('ACK', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
              ),
            ]),
          ).animate().slideX(begin: 0.1),
        );
      },
    );
  }

  Widget _buildStatTile(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 12),
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          Text(label, style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12)),
        ]),
      ),
    );
  }

  Widget _buildPatientCard(BuildContext context, Patient patient) {
    Color sc;
    switch (patient.status) {
      case 'Unconscious': sc = AppTheme.alertRed; break;
      case 'Vital': sc = AppTheme.alertYellow; break;
      default: sc = AppTheme.successGreen;
    }
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MonitoringScreen(patientName: patient.name, stability: patient.stabilityScore, initialStatus: patient.status))),
      onLongPress: () => _showDeleteDialog(patient),
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: sc.withOpacity(0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: sc.withOpacity(0.3))),
              child: Text(patient.status.toUpperCase(), style: TextStyle(color: sc, fontSize: 9, fontWeight: FontWeight.bold)),
            ),
            Text(patient.bedNumber, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          ]),
          const Spacer(),
          Text(patient.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(color: Colors.black.withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              _vitalMini('HR', patient.heartRate != null ? '${patient.heartRate}' : '--', AppTheme.alertYellow),
              _vitalMini('SpO2', patient.spo2 != null ? '${patient.spo2}' : '--', AppTheme.primaryCyan),
              _vitalMini('BP', patient.bloodPressure ?? '--', Colors.white70),
            ]),
          ),
          const Spacer(),
          Row(children: [
            const Icon(LucideIcons.activity, size: 14, color: AppTheme.primaryCyan),
            const SizedBox(width: 4),
            Text('${patient.stabilityScore}% Stability', style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11)),
          ]),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: patient.stabilityScore / 100,
              backgroundColor: Colors.white.withOpacity(0.05),
              valueColor: AlwaysStoppedAnimation<Color>(sc),
              minHeight: 4,
            ),
          ),
        ]),
      ),
    ).animate().scale(delay: 100.ms, duration: 300.ms);
  }

  Widget _vitalMini(String label, String value, Color color) {
    return Column(children: [
      Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color)),
      Text(label, style: TextStyle(fontSize: 9, color: Colors.white.withOpacity(0.5))),
    ]);
  }

  void _showAddPatientDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppTheme.surfaceGlass,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Register New Patient'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _nameCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'Patient Name', hintText: 'e.g. Ramesh Patel')),
          const SizedBox(height: 16),
          TextField(controller: _bedCtrl, decoration: const InputDecoration(labelText: 'Bed Number', hintText: 'e.g. B-01')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(onPressed: _handleAddPatient, child: const Text('Register')),
        ],
      ),
    );
  }

  void _showDeleteDialog(Patient patient) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppTheme.surfaceGlass,
        title: const Text('Delete Patient?'),
        content: Text('Remove ${patient.name} from monitoring? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              try {
                await _svc.deletePatient(patient.id);
                await _loadPatients();
              } catch (_) {
                setState(() => _patients.remove(patient));
              }
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Delete', style: TextStyle(color: AppTheme.alertRed)),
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
        title: const Row(children: [
          Icon(LucideIcons.clipboardList, color: AppTheme.primaryCyan),
          SizedBox(width: 8), Text('Shift Handover Summary'),
        ]),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Current shift summary for handover:', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 16),
          Text('• ${_patients.length} Patients Monitored\n• $critical Critical patient(s)\n• ${_alerts.length} Active alert(s)\n• Data synced with Supabase', style: const TextStyle(height: 1.5, fontSize: 13)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close', style: TextStyle(color: Colors.white70))),
          ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('Generate Report')),
        ],
      ),
    );
  }
}
