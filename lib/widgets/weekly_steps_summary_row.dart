// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class WeeklyStepsSummaryRow extends StatelessWidget {
  const WeeklyStepsSummaryRow({super.key, required this.selectedSteps});

  final int selectedSteps;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F7F4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ActivityStatTile(
              icon: Icons.local_fire_department_rounded,
              iconColor: const Color(0xFFFF6A1B),
              title: '${(selectedSteps * 0.04).round()} kcal',
              subtitle: 'Active Burn',
            ),
          ),
          Container(height: 24, width: 1, color: Colors.grey.shade300),
          Expanded(
            child: _ActivityStatTile(
              icon: Icons.place_rounded,
              iconColor: const Color(0xFF1565C0),
              title: '${(selectedSteps * 0.00075).toStringAsFixed(1)} km',
              subtitle: 'Distance',
            ),
          ),
          Container(height: 24, width: 1, color: Colors.grey.shade300),
          Expanded(
            child: _ActivityStatTile(
              icon: Icons.timer_rounded,
              iconColor: const Color(0xFF2E7D32),
              title: '${(selectedSteps * 0.008).round()} mins',
              subtitle: 'Active Time',
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityStatTile extends StatelessWidget {
  const _ActivityStatTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: iconColor),
                const SizedBox(width: 4),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF111111),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: Color(0xFF8C867E)),
          ),
        ],
      ),
    );
  }
}
