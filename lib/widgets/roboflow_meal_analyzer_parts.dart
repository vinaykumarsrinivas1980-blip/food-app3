part of 'roboflow_meal_analyzer_widget.dart';

extension _RoboflowMealAnalyzerParts on _RoboflowMealAnalyzerWidgetState {
  Widget _buildPhotoPreviewBox() {
    return Container(
      constraints: const BoxConstraints(minHeight: 230),
      height: _imageBytes != null ? 250 : null,
      padding: _imageBytes == null
          ? const EdgeInsets.symmetric(vertical: 22)
          : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: _imageBytes != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.memory(_imageBytes!, fit: BoxFit.cover),
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF0E6),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.lunch_dining_rounded,
                    size: 44,
                    color: Color(0xFFFF7A59),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Scan Meal Image',
                  style: TextStyle(
                    color: Color(0xFF111111),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24.0),
                  child: Text(
                    'Snap or upload a photo of your meal to calculate calories & macros',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF6F6A64),
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildCameraGalleryRow() {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _isLoading ? null : () => _pickImage(ImageSource.camera),
            icon: const Icon(Icons.camera_alt_rounded, size: 20),
            label: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Camera'),
            ),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              backgroundColor: const Color(0xFFFF7A59),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _isLoading
                ? null
                : () => _pickImage(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_rounded, size: 20),
            label: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Gallery'),
            ),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF111111),
              elevation: 0,
              side: const BorderSide(color: Color(0xFFE5DFD7), width: 1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingStatusCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: const [
          CircularProgressIndicator(color: Color(0xFFFF7A59), strokeWidth: 3),
          SizedBox(height: 16),
          Text(
            'Analyzing meal with AI...',
            style: TextStyle(
              color: Color(0xFF111111),
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Detecting food items, portions, and nutrition values',
            style: TextStyle(color: Color(0xFF6F6A64), fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorStatusCard(String errorMessage) {
    final isNotice =
        errorMessage.toLowerCase().contains('token') ||
        errorMessage.toLowerCase().contains('server') ||
        errorMessage.toLowerCase().contains('error');
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4EE),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFCCBC), width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFFF7A59).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isNotice ? Icons.info_outline_rounded : Icons.no_meals_rounded,
              color: const Color(0xFFFF7A59),
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isNotice ? 'Analysis Notice' : 'No Food Detected',
                  style: const TextStyle(
                    color: Color(0xFF111111),
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  errorMessage,
                  style: const TextStyle(
                    color: Color(0xFF5D4037),
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
