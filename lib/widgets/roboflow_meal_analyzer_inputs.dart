part of 'roboflow_meal_analyzer_widget.dart';

extension _RoboflowMealAnalyzerInputs on _RoboflowMealAnalyzerWidgetState {
  List<Widget> _buildTextEntryAndStatusSection() {
    return [
      // Text-based Meal Entry Card (if user missed photo)
      Container(
        padding: const EdgeInsets.all(20),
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(
                  Icons.edit_note_rounded,
                  color: Color(0xFFFF7A59),
                  size: 24,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Or Add Meal in Text Format',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF111111),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Forgot to take a photo? Type what you ate and how many grams to calculate nutrition.',
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF6F6A64),
                height: 1.3,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _textFoodController,
              decoration: InputDecoration(
                labelText: 'What did you eat?',
                hintText: 'e.g. 2 Rotis, Paneer Curry & Dal',
                prefixIcon: const Icon(
                  Icons.fastfood_outlined,
                  color: Color(0xFFFF7A59),
                ),
                filled: true,
                fillColor: const Color(0xFFF9F7F4),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFFE5DFD7)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFFE5DFD7)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                    color: Color(0xFFFF7A59),
                    width: 1.5,
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _textGramController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Weight in Grams',
                      hintText: 'e.g. 250',
                      suffixText: 'g',
                      prefixIcon: const Icon(
                        Icons.scale_outlined,
                        color: Color(0xFFFF7A59),
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF9F7F4),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Color(0xFFE5DFD7)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Color(0xFFE5DFD7)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(
                          color: Color(0xFFFF7A59),
                          width: 1.5,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _analyzeMealFromText,
                    icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Calculate'),
                    ),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 16,
                      ),
                      backgroundColor: const Color(0xFF111111),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),

      // Loading State
      if (_isLoading) _buildLoadingStatusCard(),

      // Error Display
      if (_errorMessage != null) ...[
        _buildErrorStatusCard(_errorMessage!),
        const SizedBox(height: 16),
      ],

      // Nutrition Results Display
      if (_nutritionResult != null) ...[
        _buildNutritionSummaryCard(_nutritionResult!.totals),
        const SizedBox(height: 16),
        _buildItemsTable(_nutritionResult!.items),
        const SizedBox(height: 16),
        if (_nutritionResult!.disclaimer != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0),
            child: Text(
              'Note: ${_nutritionResult!.disclaimer}',
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF8D8881),
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _isSaving ? null : _logMealToFoodLog,
          icon: _isSaving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check_circle_rounded, size: 22),
          label: Text(_isSaving ? 'Saving...' : 'Log Meal to Daily Food Log'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFFF7A59),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 18),
            elevation: 4,
            shadowColor: const Color(0x40FF7A59),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ];
  }
}
