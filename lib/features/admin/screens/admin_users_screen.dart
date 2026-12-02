import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../admin_strings.dart';
import '../models/admin_models.dart';
import '../services/admin_service.dart';
import '../widgets/admin_state_views.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key, required this.adminService});

  final AdminService adminService;

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _filter = 'all'; // 'all' | 'free' | 'pro' | 'blocked'
  final Set<String> _processingUids = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleBlock(CafeUserModel user) async {
    if (_processingUids.contains(user.uid)) return;
    setState(() => _processingUids.add(user.uid));
    final nextBlocked = !user.blocked;
    try {
      await widget.adminService.setUserBlocked(user.uid, nextBlocked);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextBlocked
                ? AdminStrings.userBlockedSuccess
                : AdminStrings.userUnblockedSuccess,
          ),
          backgroundColor: nextBlocked ? Colors.orange : Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AdminService.isPermissionDenied(e)
                ? AdminStrings.permissionDenied
                : '${AdminStrings.genericError} ($e)',
          ),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _processingUids.remove(user.uid));
    }
  }

  Future<void> _confirmAndDeleteUser(CafeUserModel user) async {
    if (_processingUids.contains(user.uid)) return;
    final confirmController = TextEditingController();
    String? dialogError;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.delete_forever_rounded, color: AppTheme.errorRed),
              SizedBox(width: 8),
              Expanded(child: Text(AdminStrings.deleteUserTitle)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                AdminStrings.deleteUserWarning,
                style: TextStyle(fontSize: 13.5, color: AppTheme.textDark),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundCream,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppTheme.lightBrown.withValues(alpha: 0.25),
                  ),
                ),
                child: SelectableText(
                  user.email,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryBrown,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: AdminStrings.deleteEmailHint,
                  errorText: dialogError,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(AdminStrings.cancel),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.errorRed,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                if (confirmController.text.trim().toLowerCase() !=
                    user.email.trim().toLowerCase()) {
                  setDialogState(() {
                    dialogError = AdminStrings.deleteEmailMismatch;
                  });
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text(AdminStrings.deleteUser),
            ),
          ],
        ),
      ),
    );

    confirmController.dispose();
    if (confirmed != true) return;

    setState(() => _processingUids.add(user.uid));
    try {
      await widget.adminService.deleteUser(user.uid);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(AdminStrings.userDeletedSuccess),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AdminService.isPermissionDenied(e)
                ? AdminStrings.permissionDenied
                : '${AdminStrings.genericError} ($e)',
          ),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _processingUids.remove(user.uid));
    }
  }

  List<CafeUserModel> _applyFilters(List<CafeUserModel> users) {
    final q = _searchQuery.trim().toLowerCase();
    return users.where((u) {
      if (_filter == 'free' && u.isProActive) return false;
      if (_filter == 'pro' && !u.isProActive) return false;
      if (_filter == 'blocked' && !u.blocked) return false;

      if (q.isNotEmpty) {
        return u.name.toLowerCase().contains(q) ||
            u.email.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildSearchAndFilters(),
        Expanded(
          child: StreamBuilder<List<CafeUserModel>>(
            stream: widget.adminService.watchAllUsers(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const AdminLoadingView(message: AdminStrings.loading);
              }
              if (snapshot.hasError) {
                return AdminErrorView(
                  isPermissionDenied:
                      AdminService.isPermissionDenied(snapshot.error!),
                  errorMessage: snapshot.error.toString(),
                  onRetry: () => setState(() {}),
                );
              }

              final allUsers = snapshot.data ?? [];
              final filtered = _applyFilters(allUsers);

              if (filtered.isEmpty) {
                return const AdminEmptyView(
                  message: AdminStrings.noUsersFound,
                  icon: Icons.people_outline_rounded,
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                itemBuilder: (context, index) => _buildUserCard(filtered[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSearchAndFilters() {
    final filters = [
      (key: 'all', label: 'সবাই'),
      (key: 'pro', label: 'প্রো ইউজার'),
      (key: 'free', label: 'ফ্রি ইউজার'),
      (key: 'blocked', label: 'ব্লকড'),
    ];

    return Container(
      color: AppTheme.surfaceWhite,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: AdminStrings.userSearchHint,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: filters.map((f) {
                final isSelected = _filter == f.key;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f.label),
                    selected: isSelected,
                    selectedColor: AppTheme.primaryBrown,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : AppTheme.textDark,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                    onSelected: (_) => setState(() => _filter = f.key),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserCard(CafeUserModel user) {
    final isProcessing = _processingUids.contains(user.uid);
    final isPro = user.isProActive;
    final planColor = isPro ? Colors.green.shade700 : Colors.blueGrey;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: AppTheme.surfaceWhite,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: user.blocked
              ? AppTheme.errorRed.withValues(alpha: 0.35)
              : AppTheme.lightBrown.withValues(alpha: 0.16),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: user.blocked
                      ? AppTheme.errorRed.withValues(alpha: 0.12)
                      : AppTheme.primaryBrown.withValues(alpha: 0.12),
                  child: Text(
                    (user.name.isNotEmpty ? user.name[0] : user.email[0])
                        .toUpperCase(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: user.blocked
                          ? AppTheme.errorRed
                          : AppTheme.primaryBrown,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name.isEmpty ? AdminStrings.unknownUser : user.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15.5,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      SelectableText(
                        user.email,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.lightBrown,
                        ),
                      ),
                    ],
                  ),
                ),
                if (user.blocked)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.errorRed.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      AdminStrings.blockedBadge,
                      style: TextStyle(
                        color: AppTheme.errorRed,
                        fontWeight: FontWeight.bold,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _InfoPill(
                  icon: Icons.workspace_premium_rounded,
                  label:
                      '${AdminStrings.planLabel}: ${AdminFormatters.planDisplayName(user.plan)}',
                  color: planColor,
                ),
                if (user.planExpiresAt != null)
                  _InfoPill(
                    icon: Icons.event_rounded,
                    label:
                        '${AdminStrings.expiryLabel}: ${AdminFormatters.formatDate(user.planExpiresAt)}',
                    color: AppTheme.primaryBrown,
                  ),
                if (user.createdAt != null)
                  _InfoPill(
                    icon: Icons.access_time_rounded,
                    label: 'যোগদান: ${AdminFormatters.formatDate(user.createdAt)}',
                    color: AppTheme.lightBrown,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isProcessing ? null : () => _toggleBlock(user),
                    icon: Icon(
                      user.blocked
                          ? Icons.lock_open_rounded
                          : Icons.block_rounded,
                      size: 17,
                      color: user.blocked ? Colors.green : Colors.orange.shade800,
                    ),
                    label: Text(
                      user.blocked
                          ? AdminStrings.unblockUser
                          : AdminStrings.blockUser,
                      style: TextStyle(
                        color:
                            user.blocked ? Colors.green : Colors.orange.shade800,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.errorRed,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: isProcessing
                        ? null
                        : () => _confirmAndDeleteUser(user),
                    icon: isProcessing
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.delete_outline_rounded, size: 17),
                    label: const Text(AdminStrings.deleteUser),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
