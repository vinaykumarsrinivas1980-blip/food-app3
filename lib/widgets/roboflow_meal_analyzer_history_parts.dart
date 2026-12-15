part of 'roboflow_meal_analyzer_widget.dart';

extension _RoboflowMealAnalyzerHistoryParts
    on _RoboflowMealAnalyzerWidgetState {
  Widget _buildSavedPhotoWidget(FoodLogEntry entry) {
    if (entry.photoBase64 != null && entry.photoBase64!.trim().isNotEmpty) {
      try {
        final bytes = base64Decode(entry.photoBase64!);
        return Image.memory(bytes, fit: BoxFit.cover);
      } catch (_) {}
    }

    if (entry.photoPath != null && entry.photoPath!.trim().isNotEmpty) {
      final file = File(entry.photoPath!);
      if (file.existsSync()) {
        return Image.file(file, fit: BoxFit.cover);
      }
    }

    return Container(
      color: const Color(0xFFFFF0E6),
      child: const Center(
        child: Icon(Icons.fastfood_rounded, size: 48, color: Color(0xFFFF7A59)),
      ),
    );
  }

  Widget _buildMiniBadge(String text, Color color, Color bg, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTimestamp(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final entryDate = DateTime(dt.year, dt.month, dt.day);
    final diffDays = today.difference(entryDate).inDays;

    final hour = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    final minute = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    final timeStr = '$hour:$minute $ampm';

    if (diffDays == 0) {
      return 'Today at $timeStr';
    } else if (diffDays == 1) {
      return 'Yesterday at $timeStr';
    } else {
      return '${dt.day}/${dt.month}/${dt.year} at $timeStr';
    }
  }

  void _confirmDeleteEntry(String id, String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Logged Meal?'),
        content: Text(
          'Are you sure you want to remove "$name" from your logged meals history?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              FoodLogService.instance.removeEntry(id);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
