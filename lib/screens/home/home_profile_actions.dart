part of '../home_screen.dart';

extension _DashboardHeaderActions on _DashboardHeader {
  Future<void> _saveProfilePhoto(BuildContext context, String photoUrl) async {
    final uid = profile?.uid ?? AuthService.currentUserOrNull?.uid;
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
    final uid = profile?.uid ?? AuthService.currentUserOrNull?.uid;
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
    final uid = profile?.uid ?? AuthService.currentUserOrNull?.uid;
    if (uid == null) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to update profile.')),
      );
      return;
    }

    final professionController = TextEditingController(
      text: profile?.profession ?? '',
    );
    final ageController = TextEditingController(
      text: profile?.age?.toString() ?? '',
    );
    final heightController = TextEditingController(
      text: profile?.height?.toStringAsFixed(0) ?? '',
    );
    final weightController = TextEditingController(
      text: profile?.weight?.toStringAsFixed(1) ?? '',
    );

    const goals = [
      'Lose Weight',
      'Build Muscle',
      'Stay Active',
      'Improve Sleep',
    ];
    var selectedGoal = goals.contains(profile?.goal)
        ? profile!.goal!
        : goals.first;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Edit profile'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: professionController,
                  decoration: const InputDecoration(labelText: 'Profession'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedGoal,
                  decoration: const InputDecoration(labelText: 'Goal'),
                  items: goals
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
                      selectedGoal = value;
                    });
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ageController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Age'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: heightController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Height (cm)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: weightController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Weight (kg)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (result != true) {
      professionController.dispose();
      ageController.dispose();
      heightController.dispose();
      weightController.dispose();
      return;
    }

    final ageText = ageController.text.trim();
    final heightText = heightController.text.trim();
    final weightText = weightController.text.trim();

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
      professionController.dispose();
      ageController.dispose();
      heightController.dispose();
      weightController.dispose();
      return;
    }

    try {
      await AuthService().updateProfileDetails(
        uid: uid,
        profession: professionController.text,
        goal: selectedGoal,
        age: parsedAge,
        height: parsedHeight,
        weight: parsedWeight,
        clearProfession: professionController.text.trim().isEmpty,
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
    } finally {
      professionController.dispose();
      ageController.dispose();
      heightController.dispose();
      weightController.dispose();
    }
  }
}
