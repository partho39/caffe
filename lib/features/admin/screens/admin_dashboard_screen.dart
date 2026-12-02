import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../admin_strings.dart';
import '../models/admin_models.dart';
import '../services/admin_service.dart';
import '../widgets/admin_state_views.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    super.key,
    required this.adminService,
    required this.onNavigateTab,
  });

  final AdminService adminService;
  final void Function(int tabIndex) onNavigateTab;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _isLoading = true;
  DashboardStats? _stats;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final stats = await widget.adminService.fetchDashboardStats();
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _stats == null) {
      return const AdminLoadingView(message: AdminStrings.loading);
    }

    if (_error != null && _stats == null) {
      return AdminErrorView(
        isPermissionDenied: AdminService.isPermissionDenied(_error!),
        errorMessage: _error.toString(),
        onRetry: _loadStats,
      );
    }

    final s = _stats!;
    return RefreshIndicator(
      onRefresh: _loadStats,
      color: AppTheme.primaryBrown,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeroRevenueCard(s),
                const SizedBox(height: 14),
                _buildActionableAlertsRow(s),
                const SizedBox(height: 14),
                _buildUserBreakdownCard(s),
                const SizedBox(height: 14),
                _buildQuickActionsSection(s),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroRevenueCard(DashboardStats s) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3A2922), Color(0xFF5A4035)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryBrown.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.accentGold.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppTheme.accentGold.withValues(alpha: 0.45),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_graph_rounded,
                        color: AppTheme.accentGold, size: 14),
                    SizedBox(width: 6),
                    Text(
                      'আয়ের সারসংক্ষেপ',
                      style: TextStyle(
                        color: AppTheme.accentGold,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Material(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _loadStats,
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(
                      Icons.refresh_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      AdminStrings.totalRevenue,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AdminFormatters.formatTaka(s.totalRevenue),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 44,
                color: Colors.white.withValues(alpha: 0.16),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      AdminStrings.monthlyRevenue,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AdminFormatters.formatTaka(s.monthlyRevenue),
                      style: const TextStyle(
                        color: AppTheme.accentGold,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _HeroMiniStat(
                  label: 'অনুমোদিত পেমেন্ট',
                  value: '${s.totalApprovedPayments} টি',
                ),
                _HeroMiniStat(
                  label: 'সক্রিয় প্রোমো',
                  value: '${s.activePromoCodes} টি',
                ),
                _HeroMiniStat(
                  label: 'ব্লকড ইউজার',
                  value: '${s.blockedUsers} জন',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionableAlertsRow(DashboardStats s) {
    return Row(
      children: [
        Expanded(
          child: _AlertStatCard(
            title: AdminStrings.pendingPayments,
            count: s.pendingPayments,
            subtitle: 'যাচাইয়ের অপেক্ষায়',
            icon: Icons.hourglass_top_rounded,
            color: Colors.orange.shade800,
            onTap: () => widget.onNavigateTab(2),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _AlertStatCard(
            title: AdminStrings.openTickets,
            count: s.openTickets,
            subtitle: 'উত্তরের অপেক্ষায়',
            icon: Icons.support_agent_rounded,
            color: Colors.pink.shade700,
            onTap: () => widget.onNavigateTab(3),
          ),
        ),
      ],
    );
  }

  Widget _buildUserBreakdownCard(DashboardStats s) {
    final total = s.totalUsers;
    final proTotal =
        s.monthlyActiveUsers + s.yearlyActiveUsers + s.lifetimeUsers;
    final proPercent = total > 0 ? ((proTotal / total) * 100).round() : 0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppTheme.lightBrown.withValues(alpha: 0.14),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppTheme.primaryBrown.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.people_alt_rounded,
                  color: AppTheme.primaryBrown,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ব্যবহারকারী ও প্ল্যান বিশ্লেষণ',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textDark,
                      ),
                    ),
                    Text(
                      'মোট $total জন ব্যবহারকারী নিবন্ধিত',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.lightBrown,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.teal.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$proPercent% প্রো',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.teal.shade700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildStackedBar(s),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 560;
              final tiles = [
                _PlanLegendTile(
                  label: AdminStrings.freeUsers,
                  count: s.freeUsers,
                  color: Colors.blueGrey.shade500,
                ),
                _PlanLegendTile(
                  label: AdminStrings.monthlyActiveUsers,
                  count: s.monthlyActiveUsers,
                  color: Colors.teal.shade600,
                ),
                _PlanLegendTile(
                  label: AdminStrings.yearlyActiveUsers,
                  count: s.yearlyActiveUsers,
                  color: Colors.indigo.shade600,
                ),
                _PlanLegendTile(
                  label: AdminStrings.lifetimeUsers,
                  count: s.lifetimeUsers,
                  color: Colors.deepPurple.shade600,
                ),
              ];

              if (isWide) {
                return Row(
                  children: tiles
                      .map((t) => Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: t,
                            ),
                          ))
                      .toList(),
                );
              }

              return Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: tiles[0]),
                      const SizedBox(width: 10),
                      Expanded(child: tiles[1]),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: tiles[2]),
                      const SizedBox(width: 10),
                      Expanded(child: tiles[3]),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStackedBar(DashboardStats s) {
    final total = s.freeUsers +
        s.monthlyActiveUsers +
        s.yearlyActiveUsers +
        s.lifetimeUsers;

    if (total == 0) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 10,
          color: Colors.grey.shade200,
        ),
      );
    }

    final segments = [
      (count: s.freeUsers, color: Colors.blueGrey.shade400),
      (count: s.monthlyActiveUsers, color: Colors.teal.shade600),
      (count: s.yearlyActiveUsers, color: Colors.indigo.shade600),
      (count: s.lifetimeUsers, color: Colors.deepPurple.shade600),
    ].where((seg) => seg.count > 0).toList();

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 10,
        child: Row(
          children: segments
              .map(
                (seg) => Expanded(
                  flex: seg.count,
                  child: Container(
                    margin: const EdgeInsets.only(right: 1.5),
                    color: seg.color,
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  Widget _buildQuickActionsSection(DashboardStats s) {
    final actions = [
      (
        title: 'ব্যবহারকারী পরিচালনা',
        subtitle: 'ব্লক ও ইউজার ডিলিট',
        icon: Icons.manage_accounts_rounded,
        color: AppTheme.primaryBrown,
        tab: 1,
      ),
      (
        title: 'পেমেন্ট যাচাই',
        subtitle: '${s.pendingPayments} টি পেন্ডিং রিকোয়েস্ট',
        icon: Icons.verified_rounded,
        color: Colors.green.shade700,
        tab: 2,
      ),
      (
        title: 'সাপোর্ট চ্যাট',
        subtitle: '${s.openTickets} টি ওপেন টিকিট',
        icon: Icons.chat_rounded,
        color: Colors.pink.shade700,
        tab: 3,
      ),
      (
        title: 'প্রোমো কোড তৈরি',
        subtitle: '${s.activePromoCodes} টি সক্রিয় কোড',
        icon: Icons.local_offer_rounded,
        color: Colors.amber.shade800,
        tab: 4,
      ),
      (
        title: 'পুশ নোটিফিকেশন',
        subtitle: 'প্রোমো ও ঘোষণা পাঠান',
        icon: Icons.campaign_rounded,
        color: Colors.deepOrange.shade700,
        tab: 5,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'দ্রুত অ্যাকশন',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final crossAxisCount = constraints.maxWidth >= 900
                ? 5
                : (constraints.maxWidth >= 560 ? 3 : 2);
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: actions.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: constraints.maxWidth >= 700 ? 1.55 : 1.7,
              ),
              itemBuilder: (context, index) {
                final a = actions[index];
                return InkWell(
                  onTap: () => widget.onNavigateTab(a.tab),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceWhite,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppTheme.lightBrown.withValues(alpha: 0.15),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.025),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: a.color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(a.icon, color: a.color, size: 20),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 13,
                              color: AppTheme.lightBrown.withValues(alpha: 0.6),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              a.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.lightBrown,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _HeroMiniStat extends StatelessWidget {
  const _HeroMiniStat({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white60,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

class _AlertStatCard extends StatelessWidget {
  const _AlertStatCard({
    required this.title,
    required this.count,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final int count;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasAlert = count > 0;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: hasAlert
                ? color.withValues(alpha: 0.45)
                : AppTheme.lightBrown.withValues(alpha: 0.15),
            width: hasAlert ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: color,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textDark,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.lightBrown,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanLegendTile extends StatelessWidget {
  const _PlanLegendTile({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.backgroundCream,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textDark,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
