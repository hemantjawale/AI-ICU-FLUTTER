import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/theme.dart';
import '../../widgets/glass_card.dart';

class PatientHistoryScreen extends StatefulWidget {
  final String patientName;

  const PatientHistoryScreen({
    super.key,
    required this.patientName,
  });

  @override
  State<PatientHistoryScreen> createState() => _PatientHistoryScreenState();
}

class _PatientHistoryScreenState extends State<PatientHistoryScreen> {
  final List<Map<String, dynamic>> _logs = [
    {
      'id': '1',
      'date': DateTime.now().subtract(const Duration(days: 1)),
      'temperature': '37.1',
      'oxygen': '96',
      'food': 'Liquid diet, consumed 500ml',
      'medication': 'Paracetamol 500mg, IV fluids',
      'notes': 'Patient rested well during the night.',
    }
  ];

  void _showAddEditDialog([Map<String, dynamic>? log]) {
    final bool isEditing = log != null;
    final tempController = TextEditingController(text: log?['temperature'] ?? '');
    final oxygenController = TextEditingController(text: log?['oxygen'] ?? '');
    final foodController = TextEditingController(text: log?['food'] ?? '');
    final medsController = TextEditingController(text: log?['medication'] ?? '');
    final notesController = TextEditingController(text: log?['notes'] ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surfaceGlass,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(isEditing ? 'Edit Daily Log' : 'Add Daily Log', style: const TextStyle(color: Colors.white)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: tempController,
                decoration: const InputDecoration(labelText: 'Temperature (°C)', hintText: 'e.g. 37.0'),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: oxygenController,
                decoration: const InputDecoration(labelText: 'Oxygen Level (SpO2 %)', hintText: 'e.g. 98'),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: foodController,
                decoration: const InputDecoration(labelText: 'Food Eaten', hintText: 'e.g. Full meal, soup'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: medsController,
                decoration: const InputDecoration(labelText: 'Medication Administered', hintText: 'e.g. Aspirin, IV'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesController,
                decoration: const InputDecoration(labelText: 'Additional Notes', hintText: 'Any specific observations'),
                maxLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            onPressed: () {
              if (tempController.text.isEmpty && oxygenController.text.isEmpty) return;

              setState(() {
                if (isEditing) {
                  final index = _logs.indexWhere((l) => l['id'] == log['id']);
                  if (index != -1) {
                    _logs[index] = {
                      'id': log['id'],
                      'date': log['date'],
                      'temperature': tempController.text,
                      'oxygen': oxygenController.text,
                      'food': foodController.text,
                      'medication': medsController.text,
                      'notes': notesController.text,
                    };
                  }
                } else {
                  _logs.insert(0, {
                    'id': DateTime.now().millisecondsSinceEpoch.toString(),
                    'date': DateTime.now(),
                    'temperature': tempController.text,
                    'oxygen': oxygenController.text,
                    'food': foodController.text,
                    'medication': medsController.text,
                    'notes': notesController.text,
                  });
                }
              });
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(isEditing ? 'Log updated successfully' : 'Log added successfully'),
                  backgroundColor: AppTheme.successGreen,
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryCyan),
            child: Text(isEditing ? 'Update' : 'Save', style: const TextStyle(color: AppTheme.deepObsidian, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _deleteLog(String id) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surfaceGlass,
        title: const Text('Delete Log?'),
        content: const Text('Are you sure you want to delete this log? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _logs.removeWhere((log) => log['id'] == id);
              });
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Log deleted'), backgroundColor: AppTheme.alertRed),
              );
            },
            child: const Text('Delete', style: TextStyle(color: AppTheme.alertRed)),
          ),
        ],
      ),
    );
  }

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
              'Patient History & Daily Reports',
              style: TextStyle(fontSize: 14, color: Colors.white.withOpacity(0.5), letterSpacing: 1.2),
            ),
            Text(widget.patientName),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => _showAddEditDialog(),
            icon: const Icon(LucideIcons.filePlus, color: AppTheme.primaryCyan),
            tooltip: 'Add Daily Log',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _logs.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(LucideIcons.clipboardList, size: 64, color: Colors.white.withOpacity(0.2)),
                  const SizedBox(height: 16),
                  Text('No history or reports yet.', style: TextStyle(color: Colors.white.withOpacity(0.5))),
                ],
              ).animate().fadeIn(),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(24),
              itemCount: _logs.length,
              itemBuilder: (context, index) {
                final log = _logs[index];
                final date = log['date'] as DateTime;
                final dateStr = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

                return Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: GlassCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(LucideIcons.calendarClock, color: AppTheme.primaryCyan, size: 18),
                                const SizedBox(width: 8),
                                Text(dateStr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              ],
                            ),
                            Row(
                              children: [
                                IconButton(
                                  icon: const Icon(LucideIcons.edit2, color: Colors.white70, size: 18),
                                  onPressed: () => _showAddEditDialog(log),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                ),
                                const SizedBox(width: 16),
                                IconButton(
                                  icon: const Icon(LucideIcons.trash2, color: AppTheme.alertRed, size: 18),
                                  onPressed: () => _deleteLog(log['id']),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _buildDataRow(LucideIcons.thermometer, 'Temperature', '${log['temperature']} °C'),
                        const SizedBox(height: 8),
                        _buildDataRow(LucideIcons.wind, 'Oxygen (SpO2)', '${log['oxygen']}%'),
                        const SizedBox(height: 8),
                        _buildDataRow(LucideIcons.utensils, 'Food Eaten', log['food']),
                        const SizedBox(height: 8),
                        _buildDataRow(LucideIcons.pill, 'Medication', log['medication']),
                        if (log['notes'].toString().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _buildDataRow(LucideIcons.stickyNote, 'Notes', log['notes']),
                        ],
                      ],
                    ),
                  ).animate().slideX(begin: 0.1, delay: Duration(milliseconds: index * 100)),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddEditDialog(),
        backgroundColor: AppTheme.primaryCyan,
        icon: const Icon(LucideIcons.plus, color: AppTheme.deepObsidian),
        label: const Text('Add Log', style: TextStyle(color: AppTheme.deepObsidian, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildDataRow(IconData icon, String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: Colors.white.withOpacity(0.5)),
        const SizedBox(width: 12),
        SizedBox(
          width: 90,
          child: Text(label, style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 13)),
        ),
        Expanded(
          child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 13)),
        ),
      ],
    );
  }
}
