import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chef_account.dart';
import '../providers/notification_provider.dart';
import '../providers/providers.dart';
import '../services/time_in_service.dart';
import '../theme/app_theme.dart';
import '../widgets/vote_button.dart';
import 'chef_login_screen.dart';
import 'main_shell.dart';

/// Profile tab: shows the signed-in chef, admin chef management, and the log out action.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chef = ref.watch(activeChefProvider);
    final viewMode = ref.watch(effectiveViewModeProvider);
    final notificationsEnabled = ref.watch(notificationsEnabledProvider);
    // TODO: Enforce admin restriction server-side in firestore.rules (currently enforced in app UI only).
    final isAdmin = chef != null && (chef.isAdmin || chef.id == 'chef_1');
    final canSwitchMode = chef != null && chef.isChefOrAdmin;
    final name = chef == null ? 'User' : _titleCase(chef.name);
    final initials = name
        .split(' ')
        .where((p) => p.isNotEmpty)
        .map((p) => p[0])
        .take(2)
        .join()
        .toUpperCase();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Material(
                          color: AppColors.surface,
                          shape: const CircleBorder(
                              side: BorderSide(color: AppColors.border)),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () =>
                                ref.read(navIndexProvider.notifier).state = 0,
                            child: const SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(Icons.arrow_back_rounded,
                                  size: 20, color: AppColors.textPrimary),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Text(
                          'Profile',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    AppCard(
                      child: Row(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              gradient: AppGradients.primary,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              initials,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (chef != null) ...[
                                  const SizedBox(height: 6),
                                  AppBadge(
                                    label: chef.roleDisplayLabel,
                                    color: chef.isChefOrAdmin
                                        ? AppColors.topFlame
                                        : AppColors.success,
                                    icon: chef.isChefOrAdmin
                                        ? Icons.restaurant_rounded
                                        : Icons.how_to_vote_rounded,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (canSwitchMode) ...[
                      AppCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'App Mode',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Switch between the Kitchen Chef console and the User public poll view',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _RoleModePill(
                                    label: 'Chef Mode',
                                    icon: Icons.restaurant_rounded,
                                    selected: viewMode == AppViewMode.chef,
                                    onTap: () {
                                      ref
                                          .read(activeViewModeProvider.notifier)
                                          .state = AppViewMode.chef;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _RoleModePill(
                                    label: 'User Mode',
                                    icon: Icons.how_to_vote_rounded,
                                    selected: viewMode == AppViewMode.user,
                                    onTap: () {
                                      ref
                                          .read(activeViewModeProvider.notifier)
                                          .state = AppViewMode.user;
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (chef != null && chef.isChefOrAdmin) ...[
                      _TimeInCard(chefId: chef.id, chefName: name),
                      const SizedBox(height: 12),
                    ],
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 14),
                      onTap: () {
                        ref
                            .read(notificationsEnabledProvider.notifier)
                            .setEnabled(!notificationsEnabled);
                      },
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              notificationsEnabled
                                  ? Icons.notifications_active_rounded
                                  : Icons.notifications_none_rounded,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Push Notifications',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Alert on device when a meal plan is locked',
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: notificationsEnabled,
                            activeTrackColor: AppColors.primary,
                            activeThumbColor: Colors.white,
                            onChanged: (val) {
                              ref
                                  .read(notificationsEnabledProvider.notifier)
                                  .setEnabled(val);
                            },
                          ),
                        ],
                      ),
                    ),
                    if (isAdmin) ...[
                      const SizedBox(height: 16),
                      AppCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 14),
                        onTap: () => _openManageChefsSheet(context),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color:
                                    AppColors.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.group_rounded,
                                color: AppColors.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Manage Chefs',
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Add, edit, or deactivate chef accounts',
                                    style: TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    AppCard(
                      onTap: () async {
                        await ref.read(sessionServiceProvider).clearSession();
                        ref.read(activeChefProvider.notifier).state = null;
                        ref.read(navIndexProvider.notifier).state = 0;
                        if (context.mounted) {
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute(
                                builder: (_) => const ChefLoginScreen()),
                          );
                        }
                      },
                      child: const Row(
                        children: [
                          Icon(Icons.logout_rounded, color: AppColors.danger),
                          SizedBox(width: 14),
                          Text(
                            'Log out',
                            style: TextStyle(
                              color: AppColors.danger,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openManageChefsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black87,
      builder: (_) => const _ManageChefsSheet(),
    );
  }

  static String _titleCase(String s) {
    if (s.toUpperCase() == 'VIP SCALE' || s.toUpperCase() == 'CHEF 1') {
      return 'VIP Scale';
    }
    if (s.toUpperCase() == 'CHEF 2') return 'Jen';
    return s
        .toLowerCase()
        .split(' ')
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }
}

class _ManageChefsSheet extends ConsumerWidget {
  const _ManageChefsSheet();

  bool _canDeactivateChef(
    ChefAccount target,
    ChefAccount? activeChef,
    List<ChefAccount> allChefs,
  ) {
    if (target.id == 'chef_1') return false;
    if (activeChef != null && target.id == activeChef.id) return false;
    if (target.isAdmin) {
      final otherActiveAdmins = allChefs
          .where((c) =>
              c.id != target.id &&
              c.isActive &&
              (c.isAdmin || c.id == 'chef_1'))
          .length;
      if (otherActiveAdmins == 0) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chefsAsync = ref.watch(allChefsStreamProvider);
    final activeChef = ref.watch(activeChefProvider);
    final chefsList = chefsAsync.valueOrNull ?? ChefAccount.defaultChefs;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        border: Border(
          top: BorderSide(color: AppColors.border, width: 1.2),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4.5,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Manage Chefs',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Add new chefs, edit names/PINs, or deactivate accounts',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                    ),
                    onPressed: () => _openChefDialog(
                      context,
                      ref,
                      existingChefs: chefsList,
                    ),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    label: const Text('Add Chef'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: chefsList.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = chefsList[index];
                    final isTargetAdmin =
                        item.isAdmin || item.id == 'chef_1';
                    final isCurrentUser =
                        activeChef != null && activeChef.id == item.id;
                    final canToggleActive =
                        _canDeactivateChef(item, activeChef, chefsList);
                    final displayName = ProfileScreen._titleCase(item.name);
                    final phoneDisplay = item.phone.isNotEmpty
                        ? '+63${ChefAccount.normalizePhone(item.phone)}'
                        : 'No phone';

                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: item.isActive
                                  ? AppColors.primary.withValues(alpha: 0.14)
                                  : Colors.white.withValues(alpha: 0.06),
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              isTargetAdmin
                                  ? Icons.shield_rounded
                                  : Icons.person_rounded,
                              size: 20,
                              color: item.isActive
                                  ? AppColors.primary
                                  : AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        displayName,
                                        style: TextStyle(
                                          color: item.isActive
                                              ? AppColors.textPrimary
                                              : AppColors.textMuted,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          decoration: item.isActive
                                              ? null
                                              : TextDecoration.lineThrough,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isTargetAdmin) ...[
                                      const SizedBox(width: 6),
                                      const AppBadge(
                                        label: 'Admin',
                                        color: AppColors.primary,
                                      ),
                                    ],
                                    if (isCurrentUser) ...[
                                      const SizedBox(width: 6),
                                      const AppBadge(
                                        label: 'You',
                                        color: AppColors.success,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 2,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      phoneDisplay,
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    Text(
                                      item.isActive ? '• Active' : '• Inactive',
                                      style: TextStyle(
                                        color: item.isActive
                                            ? AppColors.success
                                            : AppColors.danger,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Tooltip(
                            message: !canToggleActive
                                ? 'Cannot deactivate admin or current account'
                                : (item.isActive
                                    ? 'Deactivate chef'
                                    : 'Reactivate chef'),
                            child: Switch.adaptive(
                              value: item.isActive,
                              activeTrackColor: AppColors.success,
                              activeThumbColor: Colors.white,
                              onChanged: canToggleActive
                                  ? (val) async {
                                      final updated =
                                          item.copyWith(isActive: val);
                                      await ref
                                          .read(firestoreServiceProvider)
                                          .saveChef(updated);
                                    }
                                  : null,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit chef',
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: AppColors.textSecondary,
                              size: 20,
                            ),
                            onPressed: () => _openChefDialog(
                              context,
                              ref,
                              existingChefs: chefsList,
                              editingChef: item,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              VoteButton(
                label: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                height: 44,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openChefDialog(
    BuildContext context,
    WidgetRef ref, {
    required List<ChefAccount> existingChefs,
    ChefAccount? editingChef,
  }) async {
    final isEditing = editingChef != null;
    final activeChef = ref.read(activeChefProvider);
    final nameCtrl = TextEditingController(text: editingChef?.name ?? '');
    final phoneCtrl = TextEditingController(
      text: editingChef != null
          ? ChefAccount.normalizePhone(editingChef.phone)
          : '',
    );
    final pinCtrl = TextEditingController(text: editingChef?.pin ?? '');
    bool isActive = editingChef?.isActive ?? true;
    String? errorText;

    final canToggleActive = isEditing &&
        _canDeactivateChef(editingChef, activeChef, existingChefs);

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Dialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        isEditing ? 'Edit Chef' : 'Add New Chef',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isEditing
                            ? 'Update chef name, 4-digit PIN, or active status'
                            : 'Enter name, 10-digit mobile number, and 4-digit PIN',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Name Field
                      TextField(
                        controller: nameCtrl,
                        decoration: InputDecoration(
                          labelText: 'Chef Name *',
                          hintText: 'e.g. Ma\'am Jen',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Mobile Number Field (+63 prefix + PhilippinePhoneFormatter)
                      TextField(
                        controller: phoneCtrl,
                        enabled: !isEditing,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          PhilippinePhoneFormatter(),
                        ],
                        decoration: InputDecoration(
                          labelText: 'Mobile Number * (10 digits)',
                          prefixText: '+63 ',
                          hintText: '9XX XXX XXXX',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 4-Digit PIN Field
                      TextField(
                        controller: pinCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
                        decoration: InputDecoration(
                          labelText: '4-Digit PIN *',
                          hintText: '4 digits',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          isDense: true,
                        ),
                      ),

                      if (isEditing) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Account Active',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Switch.adaptive(
                                value: isActive,
                                activeTrackColor: AppColors.success,
                                activeThumbColor: Colors.white,
                                onChanged: canToggleActive
                                    ? (val) =>
                                        setModalState(() => isActive = val)
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ],

                      if (errorText != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          errorText!,
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],

                      const SizedBox(height: 22),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.md),
                              ),
                            ),
                            onPressed: () async {
                              final name = nameCtrl.text.trim();
                              final normalizedPhone =
                                  ChefAccount.normalizePhone(phoneCtrl.text);
                              final pin = pinCtrl.text.trim();

                              if (name.isEmpty) {
                                setModalState(() =>
                                    errorText = 'Please enter the chef\'s name.');
                                return;
                              }
                              if (normalizedPhone.length != 10) {
                                setModalState(() => errorText =
                                    'Please enter a valid 10-digit mobile number.');
                                return;
                              }
                              if (ChefAccount.isDuplicatePhone(
                                normalizedPhone,
                                existingChefs,
                                excludeChefId: editingChef?.id,
                              )) {
                                setModalState(() => errorText =
                                    'A chef account with this mobile number already exists.');
                                return;
                              }
                              if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
                                setModalState(() => errorText =
                                    'PIN must be exactly 4 digits.');
                                return;
                              }

                              final chefToSave = isEditing
                                  ? editingChef.copyWith(
                                      name: name,
                                      phone: normalizedPhone,
                                      pin: pin,
                                      isActive: isActive,
                                    )
                                  : ChefAccount(
                                      id: 'chef_${DateTime.now().millisecondsSinceEpoch}',
                                      name: name,
                                      phone: normalizedPhone,
                                      pin: pin,
                                      password: '',
                                      isAdmin: false,
                                      isActive: true,
                                    );

                              await ref
                                  .read(firestoreServiceProvider)
                                  .saveChef(chefToSave);

                              if (activeChef != null &&
                                  activeChef.id == chefToSave.id) {
                                ref.read(activeChefProvider.notifier).state =
                                    chefToSave;
                              }

                              if (ctx.mounted) {
                                Navigator.of(ctx).pop();
                              }
                            },
                            child: Text(isEditing ? 'Save Changes' : 'Add Chef'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TimeInCard extends StatefulWidget {
  final String chefId;
  final String chefName;

  const _TimeInCard({required this.chefId, required this.chefName});

  @override
  State<_TimeInCard> createState() => _TimeInCardState();
}

class _TimeInCardState extends State<_TimeInCard> {
  String? _todayTimeIn;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    TimeInService.todayTimeInNotifier.addListener(_onNotifierChanged);
    _loadTodayTimeIn();
  }

  @override
  void dispose() {
    TimeInService.todayTimeInNotifier.removeListener(_onNotifierChanged);
    super.dispose();
  }

  void _onNotifierChanged() {
    if (mounted) {
      setState(() => _todayTimeIn = TimeInService.todayTimeInNotifier.value);
    }
  }

  Future<void> _loadTodayTimeIn() async {
    final existing = await TimeInService.getTodayTimeIn(widget.chefId);
    if (mounted) {
      setState(() => _todayTimeIn = existing);
    }
  }

  Future<void> _handleTimeIn() async {
    if (_loading || _todayTimeIn != null) return;
    setState(() => _loading = true);

    final result = await TimeInService.submitTimeIn(
      chefId: widget.chefId,
      chefName: widget.chefName,
    );

    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.success) {
        _todayTimeIn = result.timeInFormatted;
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success ? Colors.green : Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final timedIn = _todayTimeIn != null;
    return AppCard(
      onTap: timedIn || _loading ? null : _handleTimeIn,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: (timedIn ? Colors.green : Colors.red)
                  .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              timedIn ? Icons.check_circle_rounded : Icons.cancel_rounded,
              color: timedIn ? Colors.green : Colors.red,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Daily Time In',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  timedIn
                      ? 'Timed in today at $_todayTimeIn'
                      : 'Tap to record your Time In to Google Sheets',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (_loading)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else if (!timedIn)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Time In',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RoleModePill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleModePill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
        decoration: BoxDecoration(
          gradient: selected ? AppGradients.flameHorizontal : null,
          color: selected ? null : AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? Colors.transparent : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : AppColors.textSecondary,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
