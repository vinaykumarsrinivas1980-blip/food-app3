part of '../home_screen.dart';

extension _DashboardHeaderPhotoDialogs on _DashboardHeader {
  Future<void> _promptBio(BuildContext context) async {
    final controller = TextEditingController(text: profile?.bio ?? '');

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit bio'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Bio',
            hintText: 'Tell us about you',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    controller.dispose();

    if (result == null || !context.mounted) {
      return;
    }

    await _saveBio(context, result);
  }

  Future<void> _promptPhotoUrl(BuildContext context) async {
    final controller = TextEditingController(
      text: profile?.photoUrl?.trim() ?? '',
    );

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Profile photo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Paste an image URL to use as your profile photo.'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Image URL',
                hintText: 'https://example.com/photo.jpg',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Leave empty to remove the photo.',
              style: TextStyle(color: Color(0xFF6F6A64), fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop(controller.text);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    controller.dispose();

    if (result == null || !context.mounted) {
      return;
    }

    await _saveProfilePhoto(context, result);
  }

  Future<void> _captureProfilePhoto(BuildContext context) async {
    final picker = ImagePicker();
    final photo = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
      maxWidth: 1024,
    );
    if (photo == null || !context.mounted) {
      return;
    }

    await _saveProfilePhoto(context, photo.path);
  }

  void _showPhotoOptions(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take photo'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _captureProfilePhoto(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.link_rounded),
                title: const Text('Paste image URL'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _promptPhotoUrl(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Remove photo'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _saveProfilePhoto(context, '');
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
