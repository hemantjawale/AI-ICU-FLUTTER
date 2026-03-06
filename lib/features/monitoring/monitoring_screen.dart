import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../core/theme.dart';
import '../../widgets/glass_card.dart';
import 'patient_report_screen.dart';
import 'patient_history_screen.dart';

class MonitoringScreen extends StatefulWidget {
  final String patientName;
  final int stability;
  final String initialStatus;

  const MonitoringScreen({
    super.key,
    required this.patientName,
    required this.stability,
    this.initialStatus = 'Stable',
  });

  @override
  State<MonitoringScreen> createState() => _MonitoringScreenState();
}

class _MonitoringScreenState extends State<MonitoringScreen> {
  late Timer _timer;
  int _hr = 72;
  int _spo2 = 98;
  int _rr = 18;
  late String _currentCondition;
  int _salineMinutesLeft = 30;

  // AI Predictive Crash variables
  late double _couplingScore;
  double _smoothedK = 0.0;
  int _crashEtaMinutes = -1;

  @override
  void initState() {
    super.initState();
    _currentCondition = widget.initialStatus;
    _couplingScore = widget.stability.toDouble();
    _startSimulation();
  }

  void _startSimulation() {
    int tickCount = 0;
    _timer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (mounted) {
        setState(() {
          tickCount++;
          if (tickCount % 5 == 0 && _salineMinutesLeft > 0) {
            _salineMinutesLeft--;
          }
          _hr = 70 + (DateTime.now().millisecond % 20);
          _spo2 = 90 + (DateTime.now().millisecond % 10);
          _rr = 14 + (DateTime.now().millisecond % 8);
          
          // AI Logic simulation for the condition based on HR/SpO2
          if (_spo2 < 92 || _hr < 50 || _hr > 120) {
            _currentCondition = 'Vital';
          } else if (_spo2 < 85) {
            _currentCondition = 'Unconscious';
          } else {
            _currentCondition = widget.initialStatus;
          }
          
          // AI PREDICTIVE CRASH LOGIC
          // Exponential decay: Score_t = Score_0 * e^(-k * t)
          // Calculate k (decay rate) and project ETA to critical coupling score (20)
          double previousScore = _couplingScore;
          
          // Introduce a simulated decay for demonstration
          if (_currentCondition == 'Vital' || _currentCondition == 'Unconscious' || tickCount > 3) {
             double drop = 0.5 + (DateTime.now().millisecond % 15) / 10.0; // 0.5 to 1.9 per tick
             _couplingScore -= drop;
          }
          if (_couplingScore < 20) _couplingScore = 20;

          if (previousScore > _couplingScore && _couplingScore > 20) {
            // dt = 1 simulated minute per 2-second tick
            double currentK = -math.log(_couplingScore / previousScore) / 1.0; 
            _smoothedK = _smoothedK == 0.0 ? currentK : (_smoothedK * 0.7 + currentK * 0.3);
            
            if (_smoothedK > 0) {
              double minsToCrash = math.log(_couplingScore / 20.0) / _smoothedK;
              _crashEtaMinutes = minsToCrash.round();
            }
          } else if (_couplingScore <= 20) {
            _crashEtaMinutes = 0;
          } else {
            // Recovering or stable
            _smoothedK *= 0.5; 
            if (_smoothedK < 0.001) _crashEtaMinutes = -1;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Color conditionColor;
    switch(_currentCondition) {
      case 'Unconscious': conditionColor = AppTheme.alertRed; break;
      case 'Vital': conditionColor = AppTheme.alertYellow; break;
      default: conditionColor = AppTheme.successGreen;
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // AI CCTV Video Simulated Feed
          _buildCameraFeed(),
          
          // AI Saline Tracker
          _buildSalineTracker(),
          
          // Scanning Line
          _buildScanningOverlay(),

          // High-End Metadata Overlay
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildBackButton(),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          reverse: true,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              _buildHistoryButton(),
                              const SizedBox(width: 8),
                              _buildReportButton(),
                              const SizedBox(width: 8),
                              _buildVentilatorButton(),
                              const SizedBox(width: 8),
                              _buildEscalateButton(),
                              const SizedBox(width: 8),
                              _buildConditionBadge(conditionColor),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  _buildStabilityCenter(conditionColor),
                  const SizedBox(height: 16),
                  _buildTelemetryGrid(),
                  const SizedBox(height: 16),
                  _buildTimelineScroll(),
                  const SizedBox(height: 16),
                  _buildAICenter(conditionColor),
                ],
              ),
            ),
          ),
          
          // AI Bounding Box
          _buildRecognitionBox(conditionColor),
        ],
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton(
            heroTag: 'ai_assistant',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AI Assistant: Analysing current patient vitals...'), backgroundColor: AppTheme.primaryCyan));
              // Note: You can expand this into a full Chat Screen component here.
            },
            backgroundColor: AppTheme.primaryCyan,
            child: const Icon(LucideIcons.bot, color: AppTheme.deepObsidian),
            tooltip: 'Ask AI Clinical Assistant',
          ),
          const SizedBox(height: 16),
          FloatingActionButton(
            heroTag: 'voice_notes',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Voice Bedside Note recorded successfully (Offline Synced).'), backgroundColor: AppTheme.successGreen));
            },
            backgroundColor: Colors.white,
            child: const Icon(LucideIcons.mic, color: AppTheme.deepObsidian),
            tooltip: 'Hold for Voice Notes',
          ),
        ],
      ),
    );
  }

  Widget _buildCameraFeed() {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.black,
      ),
      child: InteractiveViewer(
        panEnabled: true,
        scaleEnabled: true,
        minScale: 0.8,
        maxScale: 3.5,
        child: Container(
          decoration: BoxDecoration(
            image: DecorationImage(
              // Using a high-quality medical/ICU representation image for the 3D model base
              // Showing a sick-bed environment 
              image: const NetworkImage('https://images.unsplash.com/photo-1538108149393-cebb92afe674?q=80&w=2070&auto=format&fit=crop'),
              fit: BoxFit.cover,
              colorFilter: ColorFilter.mode(
                AppTheme.primaryCyan.withOpacity(0.3),
                BlendMode.overlay,
              ),
            ),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Opacity(
                  opacity: 0.6,
                  child: Icon(LucideIcons.box, color: AppTheme.primaryCyan, size: 80),
                ),
                const SizedBox(height: 12),
                Text(
                  '3D PATIENT RENDER: ACTIVE',
                  style: TextStyle(
                    color: AppTheme.primaryCyan.withOpacity(0.8),
                    letterSpacing: 4,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'INTERACTIVE PAN & ZOOM ENABLED',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.5),
                    letterSpacing: 2,
                    fontSize: 8,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).animate().fadeIn(duration: 800.ms);
  }

  Widget _buildConditionBadge(Color color) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      borderRadius: BorderRadius.circular(12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ).animate(onPlay: (c) => c.repeat()).scale(begin: const Offset(0.8, 0.8), end: const Offset(1.2, 1.2)).fadeIn(),
          const SizedBox(width: 8),
          Text(
            _currentCondition.toUpperCase(),
            style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 13, letterSpacing: 1),
          ),
        ],
      ),
    );
  }

  Widget _buildAICenter(Color color) {
    bool isCrashing = _crashEtaMinutes >= 0 && _crashEtaMinutes < 180;
    
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.cpu, color: AppTheme.primaryCyan, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('AI CONDITION ANALYSIS', style: TextStyle(fontSize: 10, letterSpacing: 1, color: AppTheme.primaryCyan)),
                    Text(
                      'Detected State: ${_currentCondition}',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const Icon(LucideIcons.info, color: Colors.white24, size: 16),
            ],
          ),
          if (isCrashing) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.alertRed.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.alertRed.withOpacity(0.5)),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.trendingDown, color: AppTheme.alertRed, size: 16),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _crashEtaMinutes == 0 
                          ? 'AI CRASH PREDICTION: PATIENT CRITICAL'
                          : 'AI PREDICTS CRASH IN ~$_crashEtaMinutes MINS',
                      style: const TextStyle(color: AppTheme.alertRed, fontWeight: FontWeight.bold, fontSize: 11, letterSpacing: 0.5),
                    ),
                  ),
                ],
              ),
            ).animate(onPlay: (c) => c.repeat(reverse: true)).fadeIn(duration: 800.ms),
          ],
        ],
      ),
    ).animate().fadeIn(delay: 500.ms).slideY(begin: 0.1);
  }

  Widget _buildScanningOverlay() {
    return Positioned.fill(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              AppTheme.primaryCyan.withOpacity(0.08),
              Colors.transparent,
            ],
            stops: const [0.48, 0.5, 0.52],
          ),
        ),
      ),
    ).animate(onPlay: (controller) => controller.repeat())
      .moveY(begin: -600, end: 600, duration: 4.seconds);
  }

  Widget _buildBackButton() {
    return Row(
      children: [
        GestureDetector(
          onTap: () => Navigator.pop(context),
          child: GlassCard(
            padding: const EdgeInsets.all(12),
            borderRadius: BorderRadius.circular(16),
            child: const Icon(LucideIcons.chevronLeft, color: Colors.white),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Row(
            children: [
              Container(width: 6, height: 6, decoration: const BoxDecoration(color: AppTheme.alertYellow, shape: BoxShape.circle)),
              const SizedBox(width: 4),
              Text('OFFLINE MODE', style: TextStyle(fontSize: 8, color: Colors.white.withOpacity(0.5), fontWeight: FontWeight.bold)),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildReportButton() {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PatientReportScreen(
              patientName: widget.patientName,
              initialStatus: _currentCondition,
            ),
          ),
        );
      },
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        borderRadius: BorderRadius.circular(12),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.fileText, color: Colors.white, size: 14),
            SizedBox(width: 6),
            Text(
              'VIEW REPORT',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 10, letterSpacing: 1),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryButton() {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PatientHistoryScreen(
              patientName: widget.patientName,
            ),
          ),
        );
      },
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        borderRadius: BorderRadius.circular(12),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.clipboardList, color: Colors.white, size: 14),
            SizedBox(width: 6),
            Text(
              'HISTORY',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 10, letterSpacing: 1),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVentilatorButton() {
    return GestureDetector(
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: AppTheme.surfaceGlass,
            title: const Row(
              children: [
                Icon(LucideIcons.fan, color: AppTheme.alertRed),
                SizedBox(width: 8),
                Text('Ventilator Alert', style: TextStyle(color: Colors.white, fontSize: 18)),
              ],
            ),
            content: const Text(
              'AI Diagnostics: Hardware issue detected in the ventilator machine.\n\nError: Pressure flow obstruction. Maintenance is immediately required.',
              style: TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Acknowledge', style: TextStyle(color: AppTheme.primaryCyan)),
              ),
            ],
          ),
        );
      },
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        borderRadius: BorderRadius.circular(12),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.fan, color: AppTheme.alertYellow, size: 14),
            SizedBox(width: 6),
            Text(
              'CHECK VENT',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 10, letterSpacing: 1),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEscalateButton() {
    // Only show escalation button for Critical/Unconscious patients
    if (_currentCondition != 'Unconscious') return const SizedBox.shrink();

    return GestureDetector(
      onTap: () {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Escalation Sent: Attending Physician Notified.'),
          backgroundColor: AppTheme.alertRed,
        ));
      },
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        borderRadius: BorderRadius.circular(12),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.alertOctagon, color: AppTheme.alertRed, size: 14),
            SizedBox(width: 6),
            Text(
              'ESCALATE',
              style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.alertRed, fontSize: 10, letterSpacing: 1),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSalineTracker() {
    return Positioned(
      top: 130, // Just below the metadata header block
      right: 24,
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        borderRadius: BorderRadius.circular(16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.droplet, 
              color: AppTheme.primaryCyan,
              size: 20,
            ).animate(onPlay: (c) => c.repeat(reverse: true)).fadeIn(duration: 1.seconds),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Saline IV Track',
                  style: TextStyle(fontSize: 9, color: AppTheme.primaryCyan, letterSpacing: 1),
                ),
                Text(
                  'Empty in $_salineMinutesLeft mins',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
      ).animate().fadeIn(delay: 600.ms),
    );
  }

  Widget _buildStabilityCenter(Color color) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Patient Monitoring Unit',
                  style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12),
                ),
                Text(
                  widget.patientName,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ],
            ),
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 60,
                height: 60,
                child: CircularProgressIndicator(
                  value: widget.stability / 100,
                  backgroundColor: Colors.white.withOpacity(0.05),
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                  strokeWidth: 6,
                ),
              ),
              Text(
                '${widget.stability}%',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.1);
  }

  Widget _buildTelemetryGrid() {
    return Row(
      children: [
        _buildTelemetryCard('HR', '$_hr', 'bpm', LucideIcons.heart, Colors.redAccent),
        const SizedBox(width: 8),
        _buildTelemetryCard('SpO2', '$_spo2', '%', LucideIcons.wind, AppTheme.primaryCyan),
        const SizedBox(width: 8),
        _buildTelemetryCard('RR', '$_rr', '/min', LucideIcons.activity, Colors.orangeAccent),
      ],
    ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.2);
  }

  Widget _buildTimelineScroll() {
    return GlassCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('4-Hour Timeline', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70)),
              Icon(LucideIcons.lineChart, size: 14, color: AppTheme.primaryCyan.withOpacity(0.5)),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 60,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _buildTimelinePoint('10:00', 'SpO2 98%', AppTheme.successGreen),
                _buildTimelinePoint('11:30', 'Acknowledge alert', AppTheme.primaryCyan),
                _buildTimelinePoint('13:15', 'HR spike', AppTheme.alertYellow),
                _buildTimelinePoint('14:40', 'SpO2 84%', AppTheme.alertRed),
                _buildTimelinePoint('Now', 'Vitals Normalizing', Colors.white.withOpacity(0.5)),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 450.ms);
  }

  Widget _buildTimelinePoint(String time, String event, Color color) {
    return Container(
      width: 100,
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.3), borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(time, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(event, style: const TextStyle(fontSize: 10, color: Colors.white), overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildTelemetryCard(String label, String value, String unit, IconData icon, Color color) {
    return Expanded(
      child: GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(label, style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 10)),
          ],
        ),
      ),
    );
  }

  Widget _buildRecognitionBox(Color color) {
    return Positioned(
      top: 150,
      left: 60,
      right: 60,
      bottom: 200,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: color.withOpacity(0.4), width: 1.5),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Stack(
          children: [
            _buildCorner(Alignment.topLeft, color),
            _buildCorner(Alignment.topRight, color),
            _buildCorner(Alignment.bottomLeft, color),
            _buildCorner(Alignment.bottomRight, color),
            
            Positioned(
              top: 0,
              left: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: const BorderRadius.only(topLeft: Radius.circular(20)),
                ),
                child: Text(
                  'DETECTION: ${_currentCondition.toUpperCase()}',
                  style: const TextStyle(color: AppTheme.deepObsidian, fontSize: 9, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ).animate(onPlay: (controller) => controller.repeat(reverse: true))
        .scale(begin: const Offset(1, 1), end: const Offset(1.02, 1.02), duration: 2.seconds),
    );
  }

  Widget _buildCorner(Alignment alignment, Color color) {
    return Align(
      alignment: alignment,
      child: Container(
        width: 15,
        height: 15,
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}
