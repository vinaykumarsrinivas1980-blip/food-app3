part of '../home_screen.dart';

extension _DashboardHeaderPhotoDialogs on _DashboardHeader {
  Future<void> _promptBio(BuildContext context) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(
        title: 'Edit bio',
        initialValue: profile?.bio ?? '',
        labelText: 'Bio',
        hintText: 'Tell us about you',
        maxLines: 4,
      ),
    );

    if (result == null || !context.mounted) {
      return;
    }

    await _saveBio(context, result);
  }

  Future<void> _promptPhotoUrl(BuildContext context) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(
        title: 'Profile photo',
        initialValue: profile?.photoUrl?.trim() ?? '',
        labelText: 'Image URL',
        hintText: 'https://example.com/photo.jpg',
        headerText: 'Paste an image URL to use as your profile photo.',
        helperText: 'Leave empty to remove the photo.',
      ),
    );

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

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.initialValue,
    required this.labelText,
    required this.hintText,
    this.maxLines = 1,
    this.headerText,
    this.helperText,
  });

  final String title;
  final String initialValue;
  final String labelText;
  final String hintText;
  final int maxLines;
  final String? headerText;
  final String? helperText;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.headerText != null) ...[
            Text(widget.headerText!),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _controller,
            maxLines: widget.maxLines,
            decoration: InputDecoration(
              labelText: widget.labelText,
              hintText: widget.hintText,
            ),
          ),
          if (widget.helperText != null) ...[
            const SizedBox(height: 8),
            Text(
              widget.helperText!,
              style: const TextStyle(color: Color(0xFF6F6A64), fontSize: 12),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
