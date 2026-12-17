part of '../home_screen.dart';

extension _DashboardHeaderActions on _DashboardHeader {
  Future<void> _saveProfilePhoto(BuildContext context, String photoUrl) async {
    final uid = profile?.uid ?? AuthService.currentSessionOrNull?.uid;
    if (uid == null) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to update profile photo.')),
      );
      return;
    }

    try {
      await AuthService().updateProfilePhoto(uid: uid, photoUrl: photoUrl);
      if (!context.mounted) {
        return;
      }
      final message = photoUrl.trim().isEmpty
          ? 'Profile photo removed.'
          : 'Profile updated.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    } catch (error, stackTrace) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              ErrorFormatter.toUserMessage(
                error,
                context: 'HomeScreen._saveProfilePhoto',
                fallback: 'Unable to update profile photo.',
                stackTrace: stackTrace,
              ),
            ),
          ),
        );
    }
  }

  Future<void> _saveBio(BuildContext context, String bio) async {
    final uid = profile?.uid ?? AuthService.currentSessionOrNull?.uid;
    if (uid == null) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to update bio.')));
      return;
    }

    try {
      await AuthService().updateBio(uid: uid, bio: bio);
      if (!context.mounted) {
        return;
      }
      final message = bio.trim().isEmpty ? 'Bio cleared.' : 'Bio updated.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    } catch (error, stackTrace) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              ErrorFormatter.toUserMessage(
                error,
                context: 'HomeScreen._saveBio',
                fallback: 'Unable to update bio.',
                stackTrace: stackTrace,
              ),
            ),
          ),
        );
    }
  }

  Future<void> _promptProfileDetails(BuildContext context) async {
    final uid = profile?.uid ?? AuthService.currentSessionOrNull?.uid;
    if (uid == null) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to update profile.')),
      );
      return;
    }

    final result = await showDialog<_ProfileEditResult>(
      context: context,
      builder: (_) => _ProfileDetailsDialog(profile: profile),
    );

    if (result == null) {
      return;
    }

    final ageText = result.ageText.trim();
    final heightText = result.heightText.trim();
    final weightText = result.weightText.trim();

    final parsedAge = ageText.isEmpty ? null : int.tryParse(ageText);
    final parsedHeight = heightText.isEmpty
        ? null
        : double.tryParse(heightText);
    final parsedWeight = weightText.isEmpty
        ? null
        : double.tryParse(weightText);

    if ((ageText.isNotEmpty && parsedAge == null) ||
        (heightText.isNotEmpty && parsedHeight == null) ||
        (weightText.isNotEmpty && parsedWeight == null)) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter valid numeric values.')),
      );
      return;
    }

    try {
      await AuthService().updateProfileDetails(
        uid: uid,
        profession: result.professionText,
        goal: result.goal,
        age: parsedAge,
        height: parsedHeight,
        weight: parsedWeight,
        clearProfession: result.professionText.trim().isEmpty,
        clearAge: ageText.isEmpty,
        clearHeight: heightText.isEmpty,
        clearWeight: weightText.isEmpty,
      );
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Profile updated.')));
    } catch (error, stackTrace) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              ErrorFormatter.toUserMessage(
                error,
                context: 'HomeScreen._promptProfileDetails',
                fallback: 'Unable to update profile details.',
                stackTrace: stackTrace,
              ),
            ),
          ),
        );
    }
  }
}

class _ProfileEditResult {
  const _ProfileEditResult({
    required this.professionText,
    required this.goal,
    required this.ageText,
    required this.heightText,
    required this.weightText,
  });

  final String professionText;
  final String goal;
  final String ageText;
  final String heightText;
  final String weightText;
}

class _ProfileDetailsDialog extends StatefulWidget {
  const _ProfileDetailsDialog({required this.profile});

  final UserProfile? profile;

  @override
  State<_ProfileDetailsDialog> createState() => _ProfileDetailsDialogState();
}

class _ProfileDetailsDialogState extends State<_ProfileDetailsDialog> {
  static const _goals = [
    'Lose Weight',
    'Build Muscle',
    'Stay Active',
    'Improve Sleep',
  ];

  late final TextEditingController _professionController =
      TextEditingController(text: widget.profile?.profession ?? '');
  late final TextEditingController _ageController = TextEditingController(
    text: widget.profile?.age?.toString() ?? '',
  );
  late final TextEditingController _heightController = TextEditingController(
    text: widget.profile?.height?.toStringAsFixed(0) ?? '',
  );
  late final TextEditingController _weightController = TextEditingController(
    text: widget.profile?.weight?.toStringAsFixed(1) ?? '',
  );
  late String _selectedGoal = _goals.contains(widget.profile?.goal)
      ? widget.profile!.goal!
      : _goals.first;

  @override
  void dispose() {
    _professionController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit profile'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _professionController,
              decoration: const InputDecoration(labelText: 'Profession'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _selectedGoal,
              decoration: const InputDecoration(labelText: 'Goal'),
              items: _goals
                  .map(
                    (goal) => DropdownMenuItem<String>(
                      value: goal,
                      child: Text(goal),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() {
                  _selectedGoal = value;
                });
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ageController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Age'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _heightController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Height (cm)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _weightController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Weight (kg)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            _ProfileEditResult(
              professionText: _professionController.text,
              goal: _selectedGoal,
              ageText: _ageController.text,
              heightText: _heightController.text,
              weightText: _weightController.text,
            ),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
