import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme.dart';
import '../../widgets/glass_card.dart';

class PatientReportScreen extends StatelessWidget {
  final String patientName;
  final String initialStatus;

  const PatientReportScreen({
    super.key,
    required this.patientName,
    required this.initialStatus,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Daily Clinical Report',
              style: TextStyle(
                fontSize: 14,
                color: Colors.white.withOpacity(0.5),
                letterSpacing: 1.2,
              ),
            ),
            Text(patientName),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () async {
              await Printing.layoutPdf(
                onLayout: (PdfPageFormat format) async => _generatePdf(format),
              );
            },
            icon: const Icon(LucideIcons.printer),
          ),
          IconButton(
            onPressed: () async {
              final bytes = await _generatePdf(PdfPageFormat.a4);
              final xFile = XFile.fromData(bytes, mimeType: 'application/pdf', name: 'patient_report_${patientName.replaceAll(' ', '_')}.pdf');
              await Share.shareXFiles([xFile], text: 'Daily Clinical Report for $patientName');
            },
            icon: const Icon(LucideIcons.share2),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Info
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildInfoChip('ID: Pt-8492', LucideIcons.hash),
                _buildInfoChip('Date: ${DateTime.now().toString().split(' ')[0]}', LucideIcons.calendar),
                _buildInfoChip('Ward: ICU-4B', LucideIcons.mapPin),
              ],
            ).animate().fadeIn().slideX(begin: -0.1),
            
            const SizedBox(height: 24),
            
            // Clinical Summary
            const Text(
              'AI Clinical Summary',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ).animate().fadeIn(delay: 100.ms),
            const SizedBox(height: 12),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        initialStatus == 'Stable' ? LucideIcons.checkCircle : LucideIcons.alertTriangle,
                        color: initialStatus == 'Stable' ? AppTheme.successGreen : AppTheme.alertYellow,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Patient Condition: $initialStatus',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Over the last 24 hours, the patient has shown a generally stable trend in vital signs. A slight dip in SpO2 was noticed during the night shift (03:00 AM) but recovered without intervention. Hemodynamics remain within acceptable parameters for the current recovery phase.',
                    style: TextStyle(height: 1.5, color: Colors.white.withOpacity(0.8)),
                  ),
                ],
              ),
            ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1),

            const SizedBox(height: 24),

            // Vitals Average
            const Text(
              '24h Vital Averages',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ).animate().fadeIn(delay: 300.ms),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildVitalMetric('Heart Rate', '74 bpm', 'Normal: 60-100', LucideIcons.heartPulse, Colors.redAccent),
                const SizedBox(width: 12),
                _buildVitalMetric('Blood Pressure', '118/76', 'Normal: <120/80', LucideIcons.activity, AppTheme.primaryCyan),
              ],
            ).animate().fadeIn(delay: 400.ms),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildVitalMetric('SpO2', '96%', 'Normal: >95%', LucideIcons.wind, Colors.blueAccent),
                const SizedBox(width: 12),
                _buildVitalMetric('Temperature', '37.1 C', 'Normal: 36.5-37.5', LucideIcons.thermometer, Colors.orangeAccent),
              ],
            ).animate().fadeIn(delay: 500.ms),

            const SizedBox(height: 24),

            // Lab Results
            const Text(
              'Recent Lab Results',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ).animate().fadeIn(delay: 600.ms),
            const SizedBox(height: 12),
            GlassCard(
              padding: EdgeInsets.zero,
              child: ListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildLabRow('WBC Count', '8.5 x10^9/L', 'Normal', AppTheme.successGreen),
                  _buildDivider(),
                  _buildLabRow('Hemoglobin', '13.2 g/dL', 'Normal', AppTheme.successGreen),
                  _buildDivider(),
                  _buildLabRow('Potassium', '3.4 mmol/L', 'Low', AppTheme.alertYellow),
                  _buildDivider(),
                  _buildLabRow('Lactate', '1.8 mmol/L', 'Normal', AppTheme.successGreen),
                ],
              ),
            ).animate().fadeIn(delay: 700.ms).slideY(begin: 0.1),
            
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.primaryCyan),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildVitalMetric(String title, String value, String reference, IconData icon, Color color) {
    return Expanded(
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 8),
                Text(title, style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12)),
              ],
            ),
            const SizedBox(height: 12),
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(reference, style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 10)),
          ],
        ),
      ),
    );
  }

  Widget _buildLabRow(String testName, String result, String flag, Color flagColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            flex: 2,
            child: Text(testName, style: const TextStyle(fontWeight: FontWeight.w500)),
          ),
          Expanded(
            flex: 2,
            child: Text(result, style: TextStyle(color: Colors.white.withOpacity(0.8))),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: flagColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: flagColor.withOpacity(0.3)),
            ),
            child: Text(
              flag,
              style: TextStyle(color: flagColor, fontSize: 10, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(color: Colors.white.withOpacity(0.05), height: 1);
  }

  Future<Uint8List> _generatePdf(PdfPageFormat format) async {
    final pdf = pw.Document();
    
    pdf.addPage(
      pw.Page(
        pageFormat: format,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Header(level: 0, text: 'Daily Clinical Report'),
              pw.Text('Patient: $patientName'),
              pw.Text('Date: ${DateTime.now().toString().split(' ')[0]}'),
              pw.SizedBox(height: 20),
              pw.Text('AI Clinical Summary:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              pw.Text('Patient Condition: $initialStatus'),
              pw.Text('Over the last 24 hours, the patient has shown a generally stable trend in vital signs. A slight dip in SpO2 was noticed during the night shift (03:00 AM) but recovered without intervention. Hemodynamics remain within acceptable parameters for the current recovery phase.'),
              pw.SizedBox(height: 20),
              pw.Text('24h Vital Averages:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              pw.Bullet(text: 'Heart Rate: 74 bpm'),
              pw.Bullet(text: 'Blood Pressure: 118/76'),
              pw.Bullet(text: 'SpO2: 96%'),
              pw.Bullet(text: 'Temperature: 37.1 C'),
              pw.SizedBox(height: 20),
              pw.Text('Recent Lab Results:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              pw.Bullet(text: 'WBC Count: 8.5 x10^9/L (Normal)'),
              pw.Bullet(text: 'Hemoglobin: 13.2 g/dL (Normal)'),
              pw.Bullet(text: 'Potassium: 3.4 mmol/L (Low)'),
              pw.Bullet(text: 'Lactate: 1.8 mmol/L (Normal)'),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }
}
