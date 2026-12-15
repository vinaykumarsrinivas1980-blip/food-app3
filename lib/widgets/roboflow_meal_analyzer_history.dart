part of 'roboflow_meal_analyzer_widget.dart';

extension _RoboflowMealAnalyzerHistory on _RoboflowMealAnalyzerWidgetState {
  List<Widget> _buildLoggedMealsHistorySection() {
    return [
      // Persistent Logged Meal History Section (Last 2 Days)
      const SizedBox(height: 32),
      Row(
        children: [
          const Icon(Icons.history_rounded, color: Color(0xFFFF7A59), size: 22),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Logged Meals History',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF111111),
              ),
            ),
          ),
          const SizedBox(width: 8),
          StreamBuilder<List<FoodLogEntry>>(
            stream: FoodLogService.instance.entriesStream,
            initialData: FoodLogService.instance.currentEntries,
            builder: (context, snapshot) {
              final count = snapshot.data?.length ?? 0;
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF7A59).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$count saved',
                  style: const TextStyle(
                    color: Color(0xFFFF7A59),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      const SizedBox(height: 14),

      StreamBuilder<List<FoodLogEntry>>(
        stream: FoodLogService.instance.entriesStream,
        initialData: FoodLogService.instance.currentEntries,
        builder: (context, snapshot) {
          final entries = snapshot.data ?? const [];
          if (entries.isEmpty) {
            return Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x12000000),
                    blurRadius: 16,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: const Center(
                child: Text(
                  'No logged meals yet. Snap or select a food photo above to log your first meal!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF6F6A64), fontSize: 14),
                ),
              ),
            );
          }

          return ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: entries.length,
            separatorBuilder: (context, index) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              final entry = entries[index];
              return _buildSavedMealCard(entry);
            },
          );
        },
      ),
    ];
  }

  Widget _buildSavedMealCard(FoodLogEntry entry) {
    final dateStr = _formatTimestamp(entry.timestamp);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Saved Food Image Preview
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: SizedBox(height: 200, child: _buildSavedPhotoWidget(entry)),
          ),

          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title and Date/Time row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.name,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF111111),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            dateStr,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF8D8881),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: Color(0xFFD32F2F),
                      ),
                      onPressed: () =>
                          _confirmDeleteEntry(entry.id, entry.name),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Macro pill badges under image
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      if (entry.calories != null)
                        _buildMiniBadge(
                          '${entry.calories!.toInt()} kcal',
                          const Color(0xFFE65100),
                          const Color(0xFFFFF4EC),
                          Icons.local_fire_department_rounded,
                        ),
                      if (entry.proteinG != null) ...[
                        const SizedBox(width: 6),
                        _buildMiniBadge(
                          '${entry.proteinG!.toStringAsFixed(1)}g P',
                          const Color(0xFF1565C0),
                          const Color(0xFFF0F7FF),
                          Icons.fitness_center_rounded,
                        ),
                      ],
                      if (entry.carbsG != null) ...[
                        const SizedBox(width: 6),
                        _buildMiniBadge(
                          '${entry.carbsG!.toStringAsFixed(1)}g C',
                          const Color(0xFF2E7D32),
                          const Color(0xFFF2F9F2),
                          Icons.grain_rounded,
                        ),
                      ],
                      if (entry.fatG != null) ...[
                        const SizedBox(width: 6),
                        _buildMiniBadge(
                          '${entry.fatG!.toStringAsFixed(1)}g F',
                          const Color(0xFFC2185B),
                          const Color(0xFFFFF0F3),
                          Icons.water_drop_rounded,
                        ),
                      ],
                      if (entry.portionGrams != null) ...[
                        const SizedBox(width: 6),
                        _buildMiniBadge(
                          '${entry.portionGrams!.toInt()}g',
                          const Color(0xFF7B1FA2),
                          const Color(0xFFF3E5F5),
                          Icons.scale_rounded,
                        ),
                      ],
                    ],
                  ),
                ),

                // Items summary list under image
                if (entry.itemsSummary != null &&
                    entry.itemsSummary!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F6F2),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFECE6DD)),
                    ),
                    child: Text(
                      entry.itemsSummary!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF4A4640),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
