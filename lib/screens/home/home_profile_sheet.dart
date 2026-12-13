part of '../home_screen.dart';

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({required this.dashboard, required this.profile});

  final DashboardSnapshot dashboard;
  final UserProfile? profile;

  void _showProfileSheet(BuildContext context) {
    final age = profile?.age;
    final height = profile?.height;
    final weightLabel = profile?.weight == null
        ? dashboard.currentWeightLabel
        : '${profile!.weight!.toStringAsFixed(1)} kg';
    final goalLabel = profile?.goal ?? dashboard.goalLabel;
    final professionLabel = (profile?.profession?.trim().isNotEmpty ?? false)
        ? profile!.profession!.trim()
        : 'Not set';
    final bio = profile?.bio?.trim();

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    _ProfileAvatar(
                      initials: _initialsFromName(dashboard.name),
                      photoUrl: profile?.photoUrl,
                      size: 54,
                      radius: 18,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dashboard.name,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            dashboard.email,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: const Color(0xFF6F6A64)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _ProfileInfoTile(
                      label: 'Profession',
                      value: professionLabel,
                      icon: Icons.work_outline,
                    ),
                    _ProfileInfoTile(
                      label: 'Goal',
                      value: goalLabel,
                      icon: Icons.flag_rounded,
                    ),
                    _ProfileInfoTile(
                      label: 'Age',
                      value: age == null ? '0 yrs' : '$age yrs',
                      icon: Icons.cake_outlined,
                    ),
                    _ProfileInfoTile(
                      label: 'Height',
                      value: height == null
                          ? '0 cm'
                          : '${height.toStringAsFixed(0)} cm',
                      icon: Icons.height,
                    ),
                    _ProfileInfoTile(
                      label: 'Weight',
                      value: weightLabel,
                      icon: Icons.monitor_weight_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      _promptProfileDetails(context);
                    },
                    icon: const Icon(Icons.manage_accounts_outlined),
                    label: const Text('Edit profile'),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      Navigator.of(context).pushNamed(AppRoutes.healthBand);
                    },
                    icon: const Icon(Icons.bluetooth_connected),
                    label: const Text('Add device / Band Control'),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Bio',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: const Color(0xFF111111),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    (bio == null || bio.isEmpty) ? 'No bio added yet.' : bio,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF6F6A64),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      _promptBio(context);
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit bio'),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      _showPhotoOptions(context);
                    },
                    icon: Icon(
                      (profile?.photoUrl?.trim().isNotEmpty ?? false)
                          ? Icons.photo_camera_back_outlined
                          : Icons.add_a_photo_outlined,
                    ),
                    label: Text(
                      (profile?.photoUrl?.trim().isNotEmpty ?? false)
                          ? 'Change profile photo'
                          : 'Add profile photo',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final nameParts = dashboard.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .toList();
    final initials = nameParts.isEmpty
        ? 'H'
        : nameParts.map((part) => part.substring(0, 1).toUpperCase()).join();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hi, ${dashboard.name}',
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  color: const Color(0xFF131313),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _HeaderChip(
                    icon: Icons.flag_rounded,
                    label: dashboard.goalLabel,
                    backgroundColor: const Color(0xFFFFE9DB),
                    foregroundColor: const Color(0xFFFF6A1B),
                  ),
                  _HeaderChip(
                    icon: Icons.monitor_weight_outlined,
                    label: dashboard.currentWeightLabel,
                    backgroundColor: const Color(0xFFE5F1FF),
                    foregroundColor: const Color(0xFF2F80ED),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _HeaderActionButton(
              icon: Icons.bluetooth_connected,
              onTap: () =>
                  Navigator.of(context).pushNamed(AppRoutes.healthBand),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: () => _showProfileSheet(context),
              borderRadius: BorderRadius.circular(18),
              child: _ProfileAvatar(
                initials: initials,
                photoUrl: profile?.photoUrl,
                size: 58,
                radius: 18,
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _initialsFromName(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty);
    final initials = parts.take(2).map((part) => part[0]).join();
    return initials.isEmpty ? 'H' : initials.toUpperCase();
  }
}
