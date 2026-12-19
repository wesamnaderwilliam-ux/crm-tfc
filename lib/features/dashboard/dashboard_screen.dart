import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:collection/collection.dart';
import '../client/operations_widget.dart';
import '../../core/theme.dart';
import '../../providers/client_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/permissions_provider.dart';
import '../../core/supabase_config.dart';
import '../../providers/employees_provider.dart';
import '../../models/profile.dart';
import '../accounts/accounts_screen.dart';
import '../employees/employee_targets_panel.dart';
import '../../core/widgets/interactive_hover_card.dart';
import '../../core/utils/client_visibility_helper.dart';
import '../../models/client_model.dart';
import '../../providers/theme_provider.dart';


class DashboardScreen extends ConsumerStatefulWidget {
  final Function(String) onViewClient;

  const DashboardScreen({super.key, required this.onViewClient});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final TextEditingController _searchController = TextEditingController();
  final String _searchQuery = "";
  String _selectedStatus = "all";

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final permissions = ref.watch(permissionsProvider)[authState.role] ?? RolePermissions.fromDefaults(authState.role);
    final clientState = ref.watch(clientProvider);

    if (clientState.isLoading) {
      return Skeletonizer(
        enabled: true,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Container(
                height: 110,
                decoration: BoxDecoration(
                  color: TfcColors.surfaceDim,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: GridView.count(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  children: List.generate(
                    4,
                    (_) => Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: TfcColors.surfaceDim,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text("إجمالي الطلبات"),
                          SizedBox(height: 8),
                          Text("000,000"),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final employeesState = ref.watch(employeesProvider);

    // Role & Manager-hierarchy based visibility filtering
    final visibleClients = ClientVisibilityHelper.filterClients(
      clients: clientState.clients,
      authState: authState,
      allEmployees: employeesState.employees,
    );

    // Search and Status Filter logic on top of visible clients
    final filteredClients = visibleClients.where((client) {
      final matchesSearch =
          client.fullName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              client.nationalId.contains(_searchQuery) ||
              client.phoneNumber.contains(_searchQuery) ||
              (client.secondaryPhoneNumber ?? '').contains(_searchQuery);

      final matchesStatus =
          _selectedStatus == "all" || client.status == _selectedStatus;

      return matchesSearch && matchesStatus;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    // Financial calculations based on visible clients
    double totalRequestedAmount = 0;
    double approvedAmount = 0;
    double averageCreditScore = 0;
    int pendingCount = 0;

    if (visibleClients.isNotEmpty) {
      double totalCredit = 0;
      for (var c in visibleClients) {
        if (c.status != 'rejected') {
          totalRequestedAmount += c.requestedAmount;
        }
        totalCredit += c.creditScore;
        if (c.status == 'approved') {
          approvedAmount += c.requestedAmount;
        } else if (c.status == 'pending') {
          pendingCount++;
        }
      }
      averageCreditScore = totalCredit / visibleClients.length;
    }

    final themeMode = ref.watch(themeProvider);
    final isModern = themeMode.isModern;

    // Preserved existing widgets
    const targetWidget = _DashboardTargetPerformanceWidget();
    const walletWidget = _DashboardWalletWidget();
    final statusBreakdownWidget = _DashboardStatusBreakdownWidget(
      visibleClients: visibleClients,
      onViewClient: widget.onViewClient,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(
        builder: (context, screenConstraints) {
          final isMobile = screenConstraints.maxWidth < 600;

          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 10 : 14,
              vertical: isMobile ? 8 : 10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header Page Title
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  textDirection: TextDirection.rtl,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            themeMode.isTheme4
                                ? "لوحة التحكم المالية (ثيم 4 - Obsidian Gold) 👑"
                                : (themeMode.isTheme3
                                    ? "لوحة التحكم المالية (ثيم 3 - النموذج الكامل) 💎"
                                    : (isModern ? "لوحة التحكم المالية (مودرن) ✨" : "لوحة التحكم المالية")),
                            style: TextStyle(
                              fontSize: isMobile ? 16 : 20,
                              fontWeight: FontWeight.bold,
                              color: themeMode.isTheme4
                                  ? const Color(0xFFE5B842)
                                  : (isModern ? const Color(0xFFD4AF37) : TfcColors.primary),
                            ),
                          ),

                          const SizedBox(height: 2),
                          Text(
                            "مرحباً بك، ${authState.fullName} - تابع طلبات التمويل والقروض",
                            style: TextStyle(
                              color: isModern ? const Color(0xFF94A3B8) : TfcColors.outline,
                              fontSize: isMobile ? 10 : 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.refresh,
                        color: isModern ? const Color(0xFF00E5FF) : TfcColors.primary,
                      ),
                      tooltip: "تحديث",
                      onPressed: () =>
                          ref.read(clientProvider.notifier).fetchClients(bankEmployeeId: ref.read(authProvider).bankEmployeeId),
                    ),
                  ],
                ),
                SizedBox(height: isMobile ? 10 : 14),

            // 👑 THEME 4: OBSIDIAN LUXURY PROFILE HERO (من وحي التصميم التنفيذي)
            if (themeMode.isTheme4) ...[
              _buildObsidianExecutiveHero(context, authState, totalRequestedAmount, approvedAmount, isMobile),
              const SizedBox(height: 16),
            ],

            // 1. KPI Financial cards (visible conditionally if user can view analytics)
            if (permissions.canViewAnalytics) ...[
              if (isModern) ...[
                // ─── MODERN KPI CAROUSEL (Active on Windows, Tablet, Android, iOS) ───
                SizedBox(
                  height: 115,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    children: [
                      _buildModernKpiBox(
                        title: "إجمالي التمويل المطلوب",
                        value: "${_formatMoney(totalRequestedAmount)} ج.م",
                        icon: Icons.account_balance_wallet_rounded,
                        accentColor: const Color(0xFF00E5FF),
                        badge: "نشط ⚡",
                      ),
                      const SizedBox(width: 10),
                      _buildModernKpiBox(
                        title: "التمويلات المعتمدة",
                        value: "${_formatMoney(approvedAmount)} ج.م",
                        icon: Icons.check_circle_rounded,
                        accentColor: const Color(0xFF10B981),
                        badge: "معتمد ✓",
                      ),
                      const SizedBox(width: 10),
                      _buildModernKpiBox(
                        title: "متوسط الآي سكور",
                        value: "${averageCreditScore.toStringAsFixed(0)} / 850",
                        icon: Icons.speed_rounded,
                        accentColor: const Color(0xFFD4AF37),
                        badge: "ائتمان",
                      ),
                      const SizedBox(width: 10),
                      _buildModernKpiBox(
                        title: "الطلبات المعلقة",
                        value: "$pendingCount طلب",
                        icon: Icons.hourglass_top_rounded,
                        accentColor: const Color(0xFFF59E0B),
                        badge: "انتظار ⏳",
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // ─── MODERN 4 QUICK ACTION ICONS (المحفظة، التارجت، المتابعات، الحالات) ───
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildModernQuickActionIcon(
                        label: "المحفظة",
                        icon: Icons.account_balance_wallet_outlined,
                        color: const Color(0xFFD4AF37),
                        onTap: () => _openDashboardModal(context, "المحفظة والعمولات الشخصية", walletWidget),
                      ),
                      _buildModernQuickActionIcon(
                        label: "التارجت",
                        icon: Icons.track_changes_rounded,
                        color: const Color(0xFF00E5FF),
                        onTap: () => _openDashboardModal(context, "متابعة أداء التارجت", targetWidget),
                      ),
                      _buildModernQuickActionIcon(
                        label: "المتابعات",
                        icon: Icons.calendar_month_outlined,
                        color: const Color(0xFF10B981),
                        onTap: () => _openFollowUpsModal(context, visibleClients),
                      ),
                      _buildModernQuickActionIcon(
                        label: "توزيع الحالات",
                        icon: Icons.pie_chart_outline_rounded,
                        color: const Color(0xFFA855F7),
                        onTap: () => _openDashboardModal(context, "توزيع حالات الطلبات", statusBreakdownWidget),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ] else ...[
                // CLASSIC KPI GRID
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isMob = constraints.maxWidth < 600;
                    final isTab = constraints.maxWidth >= 600 &&
                        constraints.maxWidth < 1100;

                    return GridView.count(
                      crossAxisCount: isMob ? 2 : (isTab ? 2 : 4),
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: isMob ? 10 : 16,
                      mainAxisSpacing: isMob ? 10 : 16,
                      childAspectRatio: isMob ? 1.6 : 2.2,
                      children: [
                        _buildKpiCard(
                          title: "إجمالي التمويل المطلوب",
                          value: "${_formatMoney(totalRequestedAmount)} ج.م",
                          icon: Icons.payments,
                          color: isModern ? const Color(0xFF00E5FF) : TfcColors.primary,
                        ),
                        _buildKpiCard(
                          title: "التمويلات المعتمدة",
                          value: "${_formatMoney(approvedAmount)} ج.m",
                          icon: Icons.check_circle,
                          color: isModern ? const Color(0xFF10B981) : TfcColors.success,
                        ),
                        _buildKpiCard(
                          title: "متوسط التقييم الائتماني",
                          value: averageCreditScore.toStringAsFixed(0),
                          icon: Icons.speed,
                          color: isModern ? const Color(0xFFD4AF37) : TfcColors.secondary,
                          subText: "/ 850 درجة",
                        ),
                        _buildKpiCard(
                          title: "الطلبات المعلقة",
                          value: pendingCount.toString(),
                          icon: Icons.hourglass_empty,
                          color: isModern ? const Color(0xFFF59E0B) : Colors.amber,
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
              ],
            ] else ...[
              // Locked Analytics placeholder
              const GlassCard(
                padding: EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock, color: TfcColors.secondary),
                    SizedBox(width: 12),
                    Text(
                      "إحصائيات لوحة التحكم مخفية من قِبل الإدارة للمسمى الوظيفي الحالي",
                      style: TextStyle(color: TfcColors.outline),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
            ],

            if (!isModern || !isMobile) ...[
              // Target Performance Widget - visible for ALL employees
              targetWidget,
              const SizedBox(height: 12),

              // Wallet Widget - Shows personal commission details
              walletWidget,
              const SizedBox(height: 12),

              // 2. Comprehensive Status Breakdown Widget (توزيع حالات الطلبات)
              statusBreakdownWidget,
              const SizedBox(height: 24),
            ],

            // 3. Follow-ups Table (جدول المتابعات)
            Builder(
              builder: (context) {
                // Group follow-ups by client and date to resolve status overrides (taking the newest log per day)
                final Map<String, Map<String, dynamic>> resolvedFollowUps = {};

                for (var client in visibleClients) {
                  for (var log in client.history) {
                    if (log.logType == 'follow_up' && log.followUpDate != null) {
                      // Create a unique key per client and date
                      final dateKey = "${log.followUpDate!.year}-${log.followUpDate!.month}-${log.followUpDate!.day}";
                      final uniqueKey = "${client.id}_$dateKey";
                      
                      final existing = resolvedFollowUps[uniqueKey];
                      if (existing == null) {
                        resolvedFollowUps[uniqueKey] = {
                          'client': client,
                          'log': log,
                        };
                      } else {
                        // Keep the newest log (highest creation date or update)
                        final existingLog = existing['log'] as InteractionLogModel;
                        if (log.createdAt.isAfter(existingLog.createdAt)) {
                          resolvedFollowUps[uniqueKey] = {
                            'client': client,
                            'log': log,
                          };
                        }
                      }
                    }
                  }
                }

                final List<Map<String, dynamic>> allFollowUps = resolvedFollowUps.values.toList();

                // Sort by follow-up date (newest first), then by creation date
                allFollowUps.sort((a, b) {
                  final logA = a['log'] as InteractionLogModel;
                  final logB = b['log'] as InteractionLogModel;
                  final dateA = logA.followUpDate ?? logA.createdAt;
                  final dateB = logB.followUpDate ?? logB.createdAt;
                  return dateB.compareTo(dateA);
                });

                // Filter for Dashboard: Only follow-ups that are due today/overdue (pending) OR due tomorrow
                // All other distant follow-ups and completed ones will remain in the dedicated Follow-ups section
                final now = DateTime.now();
                final todayStart = DateTime(now.year, now.month, now.day);
                // End of tomorrow (inclusive): today + 2 days start
                final dayAfterTomorrowStart = todayStart.add(const Duration(days: 2));

                final pendingFollowUps = allFollowUps.where((f) {
                  final log = f['log'] as InteractionLogModel;
                  if (log.followUpStatus == 'completed') return false;
                  if (log.followUpDate == null) return false;
                  
                  // Must be due today or in the past (تاريخها جه ولم تتغير حالتها) OR due tomorrow (فاضل عليه يوم)
                  final fDate = log.followUpDate!;
                  return fDate.isBefore(dayAfterTomorrowStart);
                }).toList();

                final sortedFollowUps = pendingFollowUps;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      textDirection: TextDirection.rtl,
                      children: [
                        const Icon(Icons.schedule, color: TfcColors.primary, size: 22),
                        const SizedBox(width: 8),
                        Text(
                          "جدول المتابعات العاجلة (${pendingFollowUps.length} تتطلب إجراء اليوم / غداً)",
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          textDirection: TextDirection.rtl,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    GlassCard(
                      padding: EdgeInsets.zero,
                      borderRadius: 16,
                      child: sortedFollowUps.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(40),
                              child: Center(
                                child: Text("لا توجد متابعات حالياً",
                                    style: TextStyle(color: TfcColors.outline)),
                              ),
                            )
                          : (isModern && isMobile)
                              // ─── MODERN FEED CARDS (matches prototype .feed-card) ───
                              ? Column(
                                  children: sortedFollowUps.map((item) {
                                    final client = item['client'] as ClientModel;
                                    final log = item['log'] as InteractionLogModel;
                                    final isPending = log.followUpStatus != 'completed';
                                    final isOverdue = isPending &&
                                        log.followUpDate != null &&
                                        log.followUpDate!.isBefore(DateTime.now());
                                    final followUpDateStr = log.followUpDate != null
                                        ? "${log.followUpDate!.day}/${log.followUpDate!.month}/${log.followUpDate!.year}"
                                        : '-';
                                    // Bank badge — first 2 chars of bank name or client initials
                                    final badgeText = (client.fullName.isNotEmpty
                                            ? client.fullName.substring(0, client.fullName.length > 2 ? 2 : client.fullName.length)
                                            : "?")
                                        .trim();
                                    return InkWell(
                                      onTap: () => widget.onViewClient(client.id),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                        decoration: BoxDecoration(
                                          border: Border(
                                            bottom: BorderSide(
                                              color: Colors.white.withValues(alpha: 0.05),
                                            ),
                                          ),
                                          color: isOverdue
                                              ? Colors.redAccent.withValues(alpha: 0.04)
                                              : Colors.transparent,
                                        ),
                                        child: Row(
                                          textDirection: TextDirection.rtl,
                                          children: [
                                            // Bank Badge Circle
                                            Container(
                                              width: 40,
                                              height: 40,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                gradient: LinearGradient(
                                                  colors: isOverdue
                                                      ? [
                                                          const Color(0xFFEF4444).withValues(alpha: 0.3),
                                                          const Color(0xFFEF4444).withValues(alpha: 0.1),
                                                        ]
                                                      : [
                                                          const Color(0xFFD4AF37).withValues(alpha: 0.25),
                                                          const Color(0xFF00E5FF).withValues(alpha: 0.10),
                                                        ],
                                                ),
                                                border: Border.all(
                                                  color: isOverdue
                                                      ? const Color(0xFFEF4444).withValues(alpha: 0.4)
                                                      : const Color(0xFFD4AF37).withValues(alpha: 0.35),
                                                  width: 1,
                                                ),
                                              ),
                                              child: Center(
                                                child: Text(
                                                  badgeText,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: isOverdue ? Colors.redAccent : const Color(0xFFD4AF37),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            // Client name + date + notes
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.end,
                                                children: [
                                                  Text(
                                                    client.fullName,
                                                    style: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.bold,
                                                      color: Color(0xFFF8FAFC),
                                                    ),
                                                    overflow: TextOverflow.ellipsis,
                                                    textDirection: TextDirection.rtl,
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Row(
                                                    mainAxisAlignment: MainAxisAlignment.end,
                                                    children: [
                                                      // Status chip
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: isPending
                                                              ? (isOverdue
                                                                  ? Colors.redAccent.withValues(alpha: 0.15)
                                                                  : Colors.orangeAccent.withValues(alpha: 0.12))
                                                              : const Color(0xFF10B981).withValues(alpha: 0.12),
                                                          borderRadius: BorderRadius.circular(10),
                                                          border: Border.all(
                                                            color: isPending
                                                                ? (isOverdue
                                                                    ? Colors.redAccent.withValues(alpha: 0.5)
                                                                    : Colors.orangeAccent.withValues(alpha: 0.4))
                                                                : const Color(0xFF10B981).withValues(alpha: 0.4),
                                                            width: 0.8,
                                                          ),
                                                        ),
                                                        child: Text(
                                                          isPending
                                                              ? (isOverdue ? "⚠ متأخرة" : "⏳ معلقة")
                                                              : "✓ منجزة",
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            fontWeight: FontWeight.bold,
                                                            color: isPending
                                                                ? (isOverdue ? Colors.redAccent : Colors.orangeAccent)
                                                                : const Color(0xFF10B981),
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      // Date
                                                      Text(
                                                        followUpDateStr,
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          color: isOverdue ? Colors.redAccent : const Color(0xFF94A3B8),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  if (log.notes.isNotEmpty) ...[
                                                    const SizedBox(height: 3),
                                                    Text(
                                                      log.notes,
                                                      style: const TextStyle(
                                                        fontSize: 10,
                                                        color: Color(0xFF64748B),
                                                      ),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      textDirection: TextDirection.rtl,
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            // Arrow + Complete button
                                            Column(
                                              children: [
                                                if (isPending)
                                                  GestureDetector(
                                                    onTap: () {
                                                      ref.read(clientProvider.notifier).updateFollowUpStatus(
                                                            client.id,
                                                            log.id,
                                                            'completed',
                                                            ref.read(authProvider).fullName,
                                                          );
                                                    },
                                                    child: Container(
                                                      width: 28,
                                                      height: 28,
                                                      decoration: BoxDecoration(
                                                        shape: BoxShape.circle,
                                                        color: const Color(0xFF10B981).withValues(alpha: 0.12),
                                                        border: Border.all(
                                                          color: const Color(0xFF10B981).withValues(alpha: 0.4),
                                                        ),
                                                      ),
                                                      child: const Icon(
                                                        Icons.check,
                                                        size: 14,
                                                        color: Color(0xFF10B981),
                                                      ),
                                                    ),
                                                  ),
                                                const SizedBox(height: 4),
                                                Container(
                                                  width: 28,
                                                  height: 28,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: const Color(0xFF00E5FF).withValues(alpha: 0.10),
                                                    border: Border.all(
                                                      color: const Color(0xFF00E5FF).withValues(alpha: 0.3),
                                                    ),
                                                  ),
                                                  child: const Icon(
                                                    Icons.arrow_forward_ios,
                                                    size: 12,
                                                    color: Color(0xFF00E5FF),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                )
                              // ─── CLASSIC / DESKTOP: DataTable ───
                              : SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: DataTable(
                                    headingRowColor: WidgetStateProperty.all(
                                        // ignore: deprecated_member_use
                                        Colors.white.withOpacity(0.02)),
                                    dataRowMinHeight: 64,
                                    dataRowMaxHeight: 80,
                                    dividerThickness: 0.5,
                                    columns: const [
                                      DataColumn(
                                          label: Text("اسم العميل",
                                              style: TextStyle(color: TfcColors.primary))),
                                      DataColumn(
                                          label: Text("تاريخ المتابعة",
                                              style: TextStyle(color: TfcColors.primary))),
                                      DataColumn(
                                          label: Text("الحالة",
                                              style: TextStyle(color: TfcColors.primary))),
                                      DataColumn(
                                          label: Text("الملاحظات",
                                              style: TextStyle(color: TfcColors.primary))),
                                      DataColumn(
                                          label: Text("بواسطة",
                                              style: TextStyle(color: TfcColors.primary))),
                                      DataColumn(
                                          label: Text("المندوب",
                                              style: TextStyle(color: TfcColors.primary))),
                                      DataColumn(
                                          label: Text("الإجراءات",
                                              style: TextStyle(color: TfcColors.primary))),
                                    ],
                                    rows: sortedFollowUps.map((item) {
                                      final client = item['client'] as ClientModel;
                                      final log = item['log'] as InteractionLogModel;
                                      final isPending = log.followUpStatus != 'completed';
                                      final isOverdue = isPending && log.followUpDate != null && log.followUpDate!.isBefore(DateTime.now());

                                      String followUpDateStr = '-';
                                      if (log.followUpDate != null) {
                                        followUpDateStr = "${log.followUpDate!.day}/${log.followUpDate!.month}/${log.followUpDate!.year}";
                                      }

                                      return DataRow(
                                        // ignore: deprecated_member_use
                                        color: WidgetStateProperty.all(
                                          isOverdue
                                              // ignore: deprecated_member_use
                                              ? Colors.redAccent.withOpacity(0.04)
                                              : Colors.transparent,
                                        ),
                                        cells: [
                                          DataCell(InkWell(
                                            onTap: () => widget.onViewClient(client.id),
                                            child: Text(client.fullName,
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    decoration: TextDecoration.underline)),
                                          )),
                                          DataCell(Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (isOverdue)
                                                const Padding(
                                                  padding: EdgeInsets.only(left: 4),
                                                  child: Icon(Icons.warning_amber, size: 14, color: Colors.redAccent),
                                                ),
                                              Text(
                                                followUpDateStr,
                                                style: TextStyle(
                                                  color: isOverdue ? Colors.redAccent : null,
                                                  fontWeight: isOverdue ? FontWeight.bold : null,
                                                ),
                                              ),
                                            ],
                                          )),
                                          DataCell(
                                            PopupMenuButton<String>(
                                              tooltip: "تغيير حالة المتابعة",
                                              onSelected: (newStatus) {
                                                ref.read(clientProvider.notifier).updateFollowUpStatus(
                                                      client.id,
                                                      log.id,
                                                      newStatus,
                                                      ref.read(authProvider).fullName,
                                                    );
                                              },
                                              itemBuilder: (ctx) => [
                                                const PopupMenuItem(
                                                  value: 'pending',
                                                  child: Text("قيد المتابعة ⏳", textDirection: TextDirection.rtl),
                                                ),
                                                const PopupMenuItem(
                                                  value: 'completed',
                                                  child: Text("تمت المتابعة ✅", textDirection: TextDirection.rtl),
                                                ),
                                              ],
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: isPending
                                                      // ignore: deprecated_member_use
                                                      ? Colors.orangeAccent.withOpacity(0.1)
                                                      // ignore: deprecated_member_use
                                                      : TfcColors.success.withOpacity(0.1),
                                                  borderRadius: BorderRadius.circular(6),
                                                  border: Border.all(
                                                    color: isPending
                                                        // ignore: deprecated_member_use
                                                        ? Colors.orangeAccent.withOpacity(0.3)
                                                        // ignore: deprecated_member_use
                                                        : TfcColors.success.withOpacity(0.3),
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      isPending ? "قيد المتابعة" : "تمت المتابعة",
                                                      style: TextStyle(
                                                        color: isPending ? Colors.orangeAccent : TfcColors.success,
                                                        fontWeight: FontWeight.bold,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                    const Icon(Icons.arrow_drop_down, size: 14, color: Colors.white60),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                          DataCell(
                                            SizedBox(
                                              width: 200,
                                              child: Text(
                                                log.notes.isNotEmpty ? log.notes : "-",
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 2,
                                                style: const TextStyle(fontSize: 12),
                                              ),
                                            ),
                                          ),
                                          DataCell(Text(log.createdBy, style: const TextStyle(fontSize: 12))),
                                          DataCell(Text(client.representativeName ?? "-", style: const TextStyle(fontSize: 12))),
                                          DataCell(
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (isPending)
                                                  IconButton(
                                                    icon: const Icon(Icons.check, color: TfcColors.success, size: 16),
                                                    tooltip: "إكمال المتابعة",
                                                    onPressed: () {
                                                      ref.read(clientProvider.notifier).updateFollowUpStatus(
                                                            client.id,
                                                            log.id,
                                                            'completed',
                                                            ref.read(authProvider).fullName,
                                                          );
                                                    },
                                                  ),
                                                IconButton(
                                                  icon: const Icon(Icons.arrow_forward_ios,
                                                      color: TfcColors.primary, size: 14),
                                                  tooltip: "فتح ملف العميل",
                                                  onPressed: () => widget.onViewClient(client.id),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      );
                                    }).toList(),
                                  ),
                                ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      );
    },
  ),
);
}

  // ─── MODERN DASHBOARD HELPER METHODS ───
  Widget _buildModernKpiBox({
    required String title,
    required String value,
    required IconData icon,
    required Color accentColor,
    required String badge,
  }) {
    return Container(
      width: 175,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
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
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Icon(icon, color: accentColor, size: 20),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModernQuickActionIcon({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
                border: Border.all(color: color.withValues(alpha: 0.35)),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openDashboardModal(BuildContext context, String title, Widget content) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, scrollController) => Column(
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                textDirection: TextDirection.rtl,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFD4AF37),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white10, height: 1),
            Expanded(
              child: SingleChildScrollView(
                controller: scrollController,
                padding: const EdgeInsets.all(16),
                child: content,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openFollowUpsModal(BuildContext context, List<ClientModel> visibleClients) {
    _openDashboardModal(
      context,
      "جدول المتابعات",
      Column(
        children: visibleClients
            .expand((client) => client.history.where((h) => h.logType == 'follow_up').map((log) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            client.fullName,
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          Text(
                            log.followUpStatus == 'completed' ? "تمت ✓" : "معلقة ⏳",
                            style: TextStyle(
                              color: log.followUpStatus == 'completed' ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        log.notes,
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                )))
            .toList(),
      ),
    );
  }

  Widget _buildStatusDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        // ignore: deprecated_member_use
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(8),
        // ignore: deprecated_member_use
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedStatus,
          dropdownColor: TfcColors.surfaceDim,
          items: const [
            DropdownMenuItem(value: "all", child: Text("كل الحالات")),
            DropdownMenuItem(value: "pending", child: Text("قيد الانتظار")),
            DropdownMenuItem(value: "iscore_inquiry", child: Text("استعلام ايسكور")),
            DropdownMenuItem(value: "preparing_documents", child: Text("تحضير الاوراق")),
            DropdownMenuItem(
                value: "under_review", child: Text("قيد الدراسة والمراجعة")),
            DropdownMenuItem(value: "at_bank", child: Text("فى البنك")),
            DropdownMenuItem(value: "approved", child: Text("مقبول")),
            DropdownMenuItem(value: "rejected", child: Text("مرفوض")),
          ],
          onChanged: (val) {
            if (val != null) {
              setState(() {
                _selectedStatus = val;
              });
            }
          },
        ),
      ),
    );
  }

  void _confirmDelete(String clientId, String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: TfcColors.surfaceDim,
        title: const Text("تأكيد الحذف", textAlign: TextAlign.right),
        content: Text("هل أنت متأكد من حذف ملف العميل '$name' نهائياً؟",
            textAlign: TextAlign.right),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("إلغاء"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              ref.read(clientProvider.notifier).deleteClient(clientId);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text("تم حذف العميل بنجاح",
                        textAlign: TextAlign.right)),
              );
            },
            child: const Text("حذف"),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiCard(
      {required String title,
      required String value,
      required IconData icon,
      required Color color,
      String? subText}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 220;

        return GlassCard(
          padding: EdgeInsets.symmetric(
            vertical: isCompact ? 10 : 16,
            horizontal: isCompact ? 10 : 16,
          ),
          borderRadius: 14,
          borderColor: color.withValues(alpha: 0.15),
          child: Row(
            textDirection: TextDirection.rtl,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: TfcColors.onSurfaceVariant,
                        fontSize: isCompact ? 10 : 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        textDirection: TextDirection.rtl,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            value,
                            style: TextStyle(
                              fontSize: isCompact ? 18 : 22,
                              fontWeight: FontWeight.bold,
                              color: color,
                            ),
                          ),
                          if (subText != null) ...[
                            const SizedBox(width: 4),
                            Text(
                              subText,
                              style: TextStyle(
                                fontSize: isCompact ? 9 : 11,
                                color: TfcColors.outline,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: EdgeInsets.all(isCompact ? 8 : 10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: isCompact ? 18 : 22),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatusChip(String status) {
    Color color;
    String label;

    switch (status) {
      case 'approved':
        color = TfcColors.success;
        label = "مقبول";
        break;
      case 'under_review':
        color = Colors.blueAccent;
        label = "قيد الدراسة";
        break;
      case 'iscore_inquiry':
        color = Colors.orangeAccent;
        label = "استعلام ايسكور";
        break;
      case 'preparing_documents':
        color = Colors.cyan;
        label = "تحضير الاوراق";
        break;
      case 'at_bank':
        color = Colors.deepPurpleAccent;
        label = "فى البنك";
        break;
      case 'rejected':
        color = Colors.redAccent;
        label = "مرفوض";
        break;
      default:
        color = Colors.amber;
        label = "معلق";
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        // ignore: deprecated_member_use
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        // ignore: deprecated_member_use
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        label,
        style:
            TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12),
      ),
    );
  }

  Color _getCreditScoreColor(int score) {
    if (score >= 700) return TfcColors.success;
    if (score >= 600) return Colors.amber;
    return Colors.redAccent;
  }

  String _formatMoney(double value) {
    if (value >= 1000000) {
      return "${(value / 1000000).toStringAsFixed(2)}M";
    }
    if (value >= 1000) {
      return "${(value / 1000).toStringAsFixed(0)}K";
    }
    return value.toStringAsFixed(0);
  }

  Widget _buildObsidianExecutiveHero(
    BuildContext context,
    dynamic authState,
    double totalRequested,
    double approved,
    bool isMobile,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF181A22), Color(0xFF111318)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE5B842).withValues(alpha: 0.35), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: const Color(0xFFE5B842).withValues(alpha: 0.08),
            blurRadius: 15,
            spreadRadius: -2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Row: Avatar + Name + Online badge
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFE5B842), width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFE5B842).withValues(alpha: 0.35),
                      blurRadius: 10,
                    ),
                  ],
                  gradient: const RadialGradient(
                    colors: [Color(0xFFE5B842), Color(0xFF15130D)],
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  authState.fullName.isNotEmpty ? authState.fullName[0] : "T",
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      authState.fullName,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      "استشاري تمويل أول • إدارة التوزيعات البنكية",
                      style: TextStyle(color: Color(0xFFE5B842), fontWeight: FontWeight.w600, fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF10B981), width: 1),
                ),
                child: const Text(
                  "متصل الآن 🟢",
                  style: TextStyle(color: Color(0xFF10B981), fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Duo metric boxes
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1F28),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        "${_formatMoney(totalRequested)} ج.م",
                        style: const TextStyle(color: Color(0xFFE5B842), fontWeight: FontWeight.w900, fontSize: 15),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        "إجمالي المحفظة النشطة",
                        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1F28),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        "${_formatMoney(approved)} ج.م",
                        style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.w900, fontSize: 15),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        "المعتمد النهائي المنفذ",
                        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Chips Wrap
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildObsidianChip("⚡ تمويل عقاري وشخصي", const Color(0xFFE5B842)),
              _buildObsidianChip("💼 شراء مديونيات وبنوك", const Color(0xFFE5B842)),
              _buildObsidianChip("🏦 شبكة البنوك المعتمدة", const Color(0xFF00E5FF)),
              _buildObsidianChip("📈 نسبة إنجاز 94%", const Color(0xFF10B981)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildObsidianChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 0.8),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }

}

// ============================================================
// Dashboard Target Performance Widget
// ============================================================
class _DashboardTargetPerformanceWidget extends ConsumerStatefulWidget {
  const _DashboardTargetPerformanceWidget();

  @override
  ConsumerState<_DashboardTargetPerformanceWidget> createState() => _DashboardTargetPerformanceWidgetState();
}

class _DashboardTargetPerformanceWidgetState extends ConsumerState<_DashboardTargetPerformanceWidget> {
  bool _isLoading = true;
  double _targetAmount = 0.0;
  double _achievedAmount = 0.0;
  String _monthStr = "";
  int _remainingDays = 1;
  TargetRollupNode? _userNode;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _monthStr = "${now.year}-${now.month.toString().padLeft(2, '0')}";
    
    // Calculate remaining days
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    _remainingDays = daysInMonth - now.day + 1;
    if (_remainingDays < 1) _remainingDays = 1;

    _loadTargetPerformance();
  }

  Future<void> _loadTargetPerformance() async {
    try {
      if (!SupabaseConfig.isInitialized) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      final authState = ref.read(authProvider);
      final currentUserId = authState.user?.id;
      if (currentUserId == null) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // Fetch targets for current month
      final targetsResponse = await SupabaseConfig.client
          .from('employee_targets')
          .select('*')
          .eq('target_month', _monthStr);

      // Fetch approved operations for current month
      final opsResponse = await SupabaseConfig.client
          .from('operation_entries')
          .select('*')
          .eq('status', 'approved');

      final List<dynamic> targetsRows = targetsResponse as List<dynamic>;
      final List<dynamic> opsRows = opsResponse as List<dynamic>;

      final targets = targetsRows.map((r) => EmployeeTargetModel.fromJson(r)).toList();
      final operations = opsRows.map((r) => OperationEntry.fromJson(r)).toList();

      final empState = ref.read(employeesProvider);
      final activeEmployees = empState.employees
          .where((e) => e.employeeStatus == 'active' && e.role != 'bank_employee')
          .toList();

      // Find current employee profile
      final currentProfile = activeEmployees.firstWhereOrNull((e) => e.id == currentUserId);
      if (currentProfile == null) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // Rollup calculations
      final Map<String, double> targetMap = {
        for (var t in targets) t.employeeId: t.targetAmount
      };

      // Calculate personal achieved for each active employee
      final Map<String, double> achievedMap = {};
      final now = DateTime.now();
      
      for (final emp in activeEmployees) {
        double achieved = 0.0;
        final cleanEmpName = emp.fullName.toLowerCase().trim();
        
        for (final op in operations) {
          if (op.approvalDate != null &&
              op.approvalDate!.year == now.year &&
              op.approvalDate!.month == now.month) {
            final client = ref.read(clientProvider).clients.firstWhereOrNull((c) => c.id == op.clientId);
            final repName = (client?.representativeName ?? '').toLowerCase().trim();
            
            if (repName == cleanEmpName && op.approvedAmount != null) {
              achieved += op.approvedAmount!;
            }
          }
        }
        achievedMap[emp.id] = achieved;
      }

      // Construct nodes
      final Map<String, TargetRollupNode> nodes = {
        for (var emp in activeEmployees)
          emp.id: TargetRollupNode(
            employee: emp,
            personalTarget: targetMap[emp.id] ?? 0.0,
            personalAchieved: achievedMap[emp.id] ?? 0.0,
          )
      };

      // Link children
      for (final node in nodes.values) {
        final managerId = node.employee.managerId;
        if (managerId != null && nodes.containsKey(managerId)) {
          nodes[managerId]!.children.add(node);
        }
      }

      // Find target node for current logged in user
      final userNode = nodes[currentUserId];
      if (userNode != null) {
        if (mounted) {
          setState(() {
            _userNode = userNode;
            _targetAmount = userNode.totalTarget;
            _achievedAmount = userNode.totalAchieved;
            _isLoading = false;
          });
        }
      } else {
        // Fallback if user profile node is missing
        if (mounted) {
          setState(() {
            _userNode = null;
            _targetAmount = targetMap[currentUserId] ?? 0.0;
            _achievedAmount = achievedMap[currentUserId] ?? 0.0;
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      debugPrint("Error loading dashboard target: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _fmt(double val) {
    if (val == val.roundToDouble()) return val.toInt().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
    return val.toStringAsFixed(2).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox.shrink();
    }

    if (_targetAmount <= 0) {
      return const SizedBox.shrink(); // No target set for this user, hide card
    }

    final remaining = _targetAmount - _achievedAmount;
    final remainingAmount = remaining > 0 ? remaining : 0.0;
    final double percent = (_achievedAmount / _targetAmount) * 100;
    final dailyAvgRequired = remainingAmount / _remainingDays;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        margin: const EdgeInsets.only(bottom: 24),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              TfcColors.primary.withValues(alpha: 0.08),
              Colors.orangeAccent.withValues(alpha: 0.03),
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: TfcColors.primary.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: TfcColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.track_changes, color: TfcColors.primary, size: 22),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "مقياس الأهداف البيعية (تارجت الشهر الحالي)",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: TfcColors.primary),
                      ),
                      Text(
                        "يحتوي على أهدافك الشخصية بالإضافة إلى أهداف فريقك البيعي بالتبعية",
                        style: TextStyle(color: TfcColors.outline, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    "متبقي $_remainingDays يوم",
                    style: const TextStyle(color: TfcColors.outline, fontSize: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Stats Row
            Wrap(
              spacing: 16,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("الهدف البيعي", style: TextStyle(color: TfcColors.outline, fontSize: 11)),
                    Text("${_fmt(_targetAmount)} ج.م", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("المحقق الفعلي", style: TextStyle(color: TfcColors.outline, fontSize: 11)),
                    Text(
                      "${_fmt(_achievedAmount)} ج.م", 
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: TfcColors.success)
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("المتبقي لتحقيق الهدف", style: TextStyle(color: TfcColors.outline, fontSize: 11)),
                    Text(
                      "${_fmt(remainingAmount)} ج.م", 
                      style: TextStyle(
                        fontWeight: FontWeight.bold, 
                        fontSize: 14, 
                        color: remainingAmount > 0 ? TfcColors.error : TfcColors.success
                      )
                    ),
                  ],
                ),
                Text(
                  "${percent.toStringAsFixed(1)}%",
                  style: TextStyle(
                    fontWeight: FontWeight.bold, 
                    fontSize: 20, 
                    color: percent >= 100 
                        ? TfcColors.success 
                        : percent >= 50 
                            ? Colors.orangeAccent 
                            : TfcColors.error
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Progress Bar
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: _targetAmount > 0 ? (_achievedAmount / _targetAmount).clamp(0.0, 1.0) : 0.0,
                backgroundColor: Colors.white10,
                color: percent >= 100 
                    ? TfcColors.success 
                    : percent >= 50 
                        ? Colors.orangeAccent 
                        : TfcColors.error,
                minHeight: 8,
              ),
            ),
            const SizedBox(height: 12),

            // Daily average Required
            Wrap(
              spacing: 8,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              children: [
                const Text("المتوسط اليومي المطلوب للأيام المتبقية:", style: TextStyle(color: TfcColors.outline, fontSize: 11)),
                Text(
                  remainingAmount > 0
                      ? "${_fmt(dailyAvgRequired)} ج.م / يومياً"
                      : "تم تحقيق الهدف الشهري بنجاح! 🎉",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    color: remainingAmount > 0 ? Colors.orangeAccent : TfcColors.success,
                  ),
                ),
              ],
            ),
            if (_userNode != null && _userNode!.children.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Divider(color: Colors.white10),
              const SizedBox(height: 12),
              const Row(
                children: [
                  Icon(Icons.people_outline, color: TfcColors.primary, size: 18),
                  SizedBox(width: 8),
                  Text(
                    "تفاصيل المستهدف لفريق العمل",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildMemberTargetRow(
                "أدائي الشخصي (${_userNode!.employee.fullName})",
                _userNode!.personalTarget,
                _userNode!.personalAchieved,
                isSelf: true,
              ),
              ..._userNode!.children.map((childNode) {
                return _buildMemberTargetRow(
                  childNode.employee.fullName,
                  childNode.personalTarget,
                  childNode.personalAchieved,
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMemberTargetRow(String name, double target, double achieved, {bool isSelf = false}) {
    if (target <= 0) return const SizedBox.shrink();
    
    final percent = target > 0 ? (achieved / target) * 100 : 0.0;
    final displayPercent = percent.toStringAsFixed(1);
    
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                name,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelf ? FontWeight.bold : FontWeight.normal,
                  color: isSelf ? TfcColors.primary : Colors.white70,
                ),
              ),
              Text(
                "المحقق: ${_fmt(achieved)} / المستهدف: ${_fmt(target)} ج.م ($displayPercent%)",
                style: TextStyle(
                  fontSize: 11,
                  color: percent >= 100 
                      ? TfcColors.success 
                      : percent >= 50 
                          ? Colors.orangeAccent 
                          : TfcColors.outline,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: target > 0 ? (achieved / target).clamp(0.0, 1.0) : 0.0,
              backgroundColor: Colors.white10,
              color: percent >= 100 
                  ? TfcColors.success 
                  : percent >= 50 
                      ? Colors.orangeAccent 
                      : TfcColors.error,
              minHeight: 5,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Dashboard Wallet Widget (المحفظة الشخصية)
// ============================================================
class _DashboardWalletWidget extends ConsumerStatefulWidget {
  const _DashboardWalletWidget();

  @override
  ConsumerState<_DashboardWalletWidget> createState() => _DashboardWalletWidgetState();
}

class _DashboardWalletWidgetState extends ConsumerState<_DashboardWalletWidget> {
  bool _isLoading = true;
  List<OperationEntry> _myCollectedOps = [];
  List<OperationEntry> _myUncollectedOps = [];
  double _totalCommission = 0.0;
  double _collectedCommission = 0.0;
  double _uncollectedCommission = 0.0;
  double _totalExpenses = 0.0;

  @override
  void initState() {
    super.initState();
    _loadWalletData();
  }

  // Normalized name helper to ignore spacing, Arabic hamza variations, and phone numbers
  String normalizeName(String name) {
    return name
        .replaceAll(RegExp(r'\s*\(تجريبي\)'), '')
        .replaceAll(RegExp(r'\d+'), '') // Remove any numbers/phone numbers in the name
        .replaceAll("أ", "ا")
        .replaceAll("إ", "ا")
        .replaceAll("آ", "ا")
        .replaceAll("ة", "ه")
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
  }

  Future<void> _loadWalletData() async {
    try {
      if (!SupabaseConfig.isInitialized) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      final authState = ref.read(authProvider);
      final currentUserId = authState.user?.id;
      if (currentUserId == null) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      final cleanUser = normalizeName(authState.fullName);
      final bool isManager = authState.role == 'manager';
      final bool isAdmin = authState.role == 'admin';

      // Get all employees to check manager relations
      final empState = ref.read(employeesProvider);
      final List<Profile> allProfiles = List<Profile>.from(empState.employees);
      final mySubordinates = isManager 
          ? allProfiles.where((e) => e.managerId == currentUserId).toList()
          : <Profile>[];
      
      final List<String> subordinateNames = mySubordinates
          .map((e) => normalizeName(e.fullName))
          .toList();

      // Fetch all operations with invoices
      final opsResponse = await SupabaseConfig.client
          .from('operation_entries')
          .select('*')
          .eq('has_invoice', true);

      final List<dynamic> opsRows = opsResponse as List<dynamic>;
      final operations = opsRows.map((r) => OperationEntry.fromJson(r)).toList();

      if (isAdmin) {
        // Fetch all expenses to subtract from profits
        final expResponse = await SupabaseConfig.client.from('expenses').select('*');
        final List<dynamic> expRows = expResponse as List<dynamic>;
        final List<ExpenseModel> expenses = expRows.map((r) => ExpenseModel.fromJson(r)).toList();
        
        double totalExpenses = 0.0;
        final now = DateTime.now();
        for (var exp in expenses) {
          if (exp.expenseDate.year == now.year && exp.expenseDate.month == now.month) {
            totalExpenses += exp.amount;
          }
        }

        // Admin calculations (Collected fees, Uncollected fees, Commissions)
        double totalCollectedFees = 0.0;
        double totalUncollectedFees = 0.0;
        double totalCollectedCommissions = 0.0;
        double totalUncollectedCommissions = 0.0;

        for (var op in operations) {
          if (op.approvalDate != null &&
              op.approvalDate!.year == now.year &&
              op.approvalDate!.month == now.month) {
            
            final client = ref.read(clientProvider).clients.firstWhereOrNull((c) => c.id == op.clientId);
            final repName = (client?.representativeName ?? '').toLowerCase().trim();
            final empProfile = allProfiles.firstWhereOrNull((e) => e.fullName.toLowerCase().trim() == repName);

            final fees = op.invoiceFees ?? 0.0;
            final isCollected = op.invoiceCollected == 'collected';

            double empComm = fees * 0.10;
            double mgrComm = 0.0;

            if (empProfile != null && empProfile.managerId != null) {
              final manager = allProfiles.firstWhereOrNull((e) => e.id == empProfile.managerId);
              if (manager != null && manager.role != 'admin') {
                mgrComm = fees * 0.05;
              }
            }

            final double totalComm = empComm + mgrComm;

            if (isCollected) {
              totalCollectedFees += fees;
              totalCollectedCommissions += totalComm;
            } else {
              totalUncollectedFees += fees;
              totalUncollectedCommissions += totalComm;
            }
          }
        }

        // صافي أرباح محصلة = إجمالي الأتعاب المحصلة - (إجمالي العمولات المحصلة + إجمالي المصاريف)
        final double collectedProfit = totalCollectedFees - (totalCollectedCommissions + totalExpenses);
        // أرباح غير محصلة = إجمالي الأتعاب غير المحصلة - إجمالي العمولات غير المحصلة
        final double uncollectedProfit = totalUncollectedFees - totalUncollectedCommissions;
        // صافي الأرباح الكلية المتوقعة = محصل + غير محصل
        final double totalExpectedProfit = collectedProfit + uncollectedProfit;

        if (mounted) {
          setState(() {
            _myCollectedOps = operations.where((op) => op.invoiceCollected == 'collected').toList();
            _myUncollectedOps = operations.where((op) => op.invoiceCollected != 'collected').toList();
            _totalCommission = totalExpectedProfit;
            _collectedCommission = collectedProfit;
            _uncollectedCommission = uncollectedProfit;
            _totalExpenses = totalExpenses;
            _isLoading = false;
          });
        }
        return;
      }

      // Filter operations relevant to this wallet for managers/employees
      final now = DateTime.now();
      final myOps = operations.where((op) {
        final client = ref.read(clientProvider).clients.firstWhereOrNull((c) => c.id == op.clientId);
        if (client == null) return false;
        
        final cleanRepName = normalizeName(client.representativeName ?? '');
        
        bool isPersonal = cleanRepName == cleanUser || cleanRepName.contains(cleanUser) || cleanUser.contains(cleanRepName);
        if (!isPersonal && isManager) {
          final isSub = subordinateNames.any((subName) => cleanRepName == subName || cleanRepName.contains(subName) || subName.contains(cleanRepName));
          if (!isSub) return false;
        } else if (!isPersonal) {
          return false;
        }
        return true;
      }).toList();

      final collectedThisMonth = myOps.where((op) =>
          op.invoiceCollected == 'collected' &&
          op.approvalDate != null &&
          op.approvalDate!.year == now.year &&
          op.approvalDate!.month == now.month).toList();
      final uncollected = myOps.where((op) => op.invoiceCollected != 'collected').toList();

      // Calculation of commissions
      double total = 0.0;
      double collComm = 0.0;
      double uncollComm = 0.0;

      for (var op in myOps) {
        final client = ref.read(clientProvider).clients.firstWhereOrNull((c) => c.id == op.clientId);
        final cleanRepName = normalizeName(client?.representativeName ?? '');
        final fees = op.invoiceFees ?? 0.0;
        final isCollected = op.invoiceCollected == 'collected';
        final isThisMonth = op.approvalDate != null &&
            op.approvalDate!.year == now.year &&
            op.approvalDate!.month == now.month;
        
        double comm = 0.0;
        bool isPersonal = cleanRepName == cleanUser || cleanRepName.contains(cleanUser) || cleanUser.contains(cleanRepName);
        
        if (isPersonal) {
          comm = fees * 0.10; // 10%
        } else if (isManager) {
          comm = fees * 0.05; // 5%
        }
        
        total += comm;
        if (isCollected && isThisMonth) {
          collComm += comm;
        } else if (!isCollected) {
          uncollComm += comm;
        }
      }

      if (mounted) {
        setState(() {
          _myCollectedOps = collectedThisMonth;
          _myUncollectedOps = uncollected;
          _totalCommission = total;
          _collectedCommission = collComm;
          _uncollectedCommission = uncollComm;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading wallet details: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _fmt(double val) {
    if (val == val.roundToDouble()) return val.toInt().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
    return val.toStringAsFixed(2).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
  }

  void _showDetailsDialog({required String title, required List<OperationEntry> ops, required bool isCollected}) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: TfcColors.surfaceDim,
          title: Text(
            title,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: isCollected ? TfcColors.success : Colors.orangeAccent,
              fontSize: 16,
            ),
          ),
          content: SizedBox(
            width: MediaQuery.of(context).size.width > 600 ? 500 : MediaQuery.of(context).size.width * 0.9,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: ops.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text("لا توجد فواتير في هذا القسم حالياً.", textAlign: TextAlign.center, style: TextStyle(color: TfcColors.outline)),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: ops.length,
                            separatorBuilder: (c, i) => const Divider(color: Colors.white10),
                            itemBuilder: (context, index) {
                        final op = ops[index];
                        final clientState = ref.read(clientProvider);
                        final client = clientState.clients.firstWhereOrNull((c) => c.id == op.clientId);
                        final clientName = client?.fullName ?? "عميل غير معروف";
                        
                        final authState = ref.read(authProvider);
                        final bool isAdminUser = authState.role == 'admin';
                        final cleanUser = normalizeName(authState.fullName);
                        final cleanRepName = normalizeName(client?.representativeName ?? '');
                        
                        final opFees = op.invoiceFees ?? 0.0;
                        final repName = client?.representativeName ?? 'غير محدد';

                        if (isAdminUser) {
                          // Admin view: show office profit per operation
                          final empState = ref.read(employeesProvider);
                          final allProfiles = List<Profile>.from(empState.employees);
                          final repNameLower = (client?.representativeName ?? '').toLowerCase().trim();
                          final empProfile = allProfiles.firstWhereOrNull((e) => e.fullName.toLowerCase().trim() == repNameLower);

                          double empComm = opFees * 0.10;
                          double mgrComm = 0.0;
                          if (empProfile != null && empProfile.managerId != null) {
                            final manager = allProfiles.firstWhereOrNull((e) => e.id == empProfile.managerId);
                            if (manager != null && manager.role != 'admin') {
                              mgrComm = opFees * 0.05;
                            }
                          }
                          final double totalComm = empComm + mgrComm;
                          final double officeProfit = opFees - totalComm;

                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(child: Text(clientName, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white))),
                                    Text("ربح المكتب: ${_fmt(officeProfit)} ج.م", style: TextStyle(fontWeight: FontWeight.bold, color: isCollected ? TfcColors.success : Colors.orangeAccent)),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text("البنك: ${op.bankName} - ${op.programName}", style: const TextStyle(fontSize: 11, color: TfcColors.outline)),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text("الموظف: $repName", style: const TextStyle(fontSize: 11, color: TfcColors.outline)),
                                    Text("أتعاب: ${_fmt(opFees)} ج.م", style: const TextStyle(fontSize: 11, color: Colors.white30)),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "عمولة موظف: ${_fmt(empComm)} ج.م${mgrComm > 0 ? '  |  عمولة إشراف: ${_fmt(mgrComm)} ج.م' : ''}",
                                  style: const TextStyle(fontSize: 10, color: Colors.white24),
                                ),
                              ],
                            ),
                          );
                        }

                        // Manager/Employee view: show personal commission
                        bool isPersonal = cleanRepName == cleanUser || cleanRepName.contains(cleanUser) || cleanUser.contains(cleanRepName);
                        final double myComm = isPersonal ? (opFees * 0.10) : (opFees * 0.05);
                        final String commType = isPersonal 
                            ? "عمولة شخصية (10%)" 
                            : "عمولة إشراف (5%) - $repName";

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(child: Text(clientName, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white))),
                                  Text("${_fmt(myComm)} ج.م", style: TextStyle(fontWeight: FontWeight.bold, color: isCollected ? TfcColors.success : Colors.orangeAccent)),
                                ],
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text("البنك: ${op.bankName} - ${op.programName}", style: const TextStyle(fontSize: 11, color: TfcColors.outline)),
                                  Text(commType, style: const TextStyle(fontSize: 11, color: TfcColors.outline)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              if (!isCollected) ...[
                                const SizedBox(height: 6),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.orangeAccent.withValues(alpha: 0.05),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.15)),
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(Icons.info_outline, size: 13, color: Colors.orangeAccent),
                                      SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          "سبب عدم التحصيل: الفاتورة معلقة أو قيد المتابعة المالية ولم يقم العميل بسداد المستحقات بعد.",
                                          style: TextStyle(fontSize: 10, color: Colors.orangeAccent),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                            },
                          ),
                        ),
                        // Show expenses summary for admin collected view
                        if (ref.read(authProvider).role == 'admin' && isCollected && _totalExpenses > 0) ...[
                          const Divider(color: Colors.white24, thickness: 1.5),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.redAccent.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.redAccent.withValues(alpha: 0.25)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.receipt_long, size: 20, color: Colors.redAccent),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text("إجمالي المصاريف المخصومة (هذا الشهر)", style: TextStyle(fontSize: 12, color: Colors.redAccent, fontWeight: FontWeight.bold)),
                                      const SizedBox(height: 4),
                                      Text("- ${_fmt(_totalExpenses)} ج.م", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.redAccent)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("إغلاق"),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox.shrink();
    }

    final authState = ref.watch(authProvider);
    final bool isAdmin = authState.role == 'admin';
    final totalOpsCount = _myCollectedOps.length + _myUncollectedOps.length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        margin: const EdgeInsets.only(bottom: 24),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              TfcColors.secondary.withValues(alpha: 0.08),
              Colors.cyan.withValues(alpha: 0.03),
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: TfcColors.secondary.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Title Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: TfcColors.secondary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.account_balance_wallet, color: TfcColors.secondary, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAdmin ? "المحفظة المالية للمكتب (صافي الأرباح)" : "محفظتي المالية (العمولات المستحقة)",
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: TfcColors.secondary),
                      ),
                      Text(
                        isAdmin
                            ? "تتبع صافي أرباح المكتب المتوقعة والمحصلة لشهر ${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')} بعد خصم العمولات والمصاريف"
                            : "تتبع عمولاتك الشخصية المستحقة بناءً على فواتير العمليات (10% من قيمة الأتعاب)",
                        style: const TextStyle(color: TfcColors.outline, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Large Commission Count
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAdmin ? "صافي الأرباح الكلية المتوقعة" : "إجمالي العمولات المستحقة",
                      style: const TextStyle(color: TfcColors.outline, fontSize: 11),
                    ),
                    const SizedBox(height: 4),
                    Text("${_fmt(_totalCommission)} ج.م", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 24, color: Colors.white)),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    isAdmin ? "إجمالي الفواتير النشطة: $totalOpsCount" : "إجمالي الفواتير: $totalOpsCount",
                    style: const TextStyle(color: TfcColors.outline, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(color: Colors.white10),
            const SizedBox(height: 12),

            // Split Grid
            LayoutBuilder(
              builder: (context, constraints) {
                final isMobile = constraints.maxWidth < 500;
                return Flex(
                  direction: isMobile ? Axis.vertical : Axis.horizontal,
                  children: [
                    // Collected Panel
                    Expanded(
                      flex: isMobile ? 0 : 1,
                      child: InkWell(
                        onTap: () => _showDetailsDialog(
                          title: isAdmin ? "تفاصيل أرباح العمليات المحصلة" : "تفاصيل الفواتير المحصلة",
                          ops: _myCollectedOps,
                          isCollected: true,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        child: Tooltip(
                          message: isAdmin ? "انقر لعرض تفاصيل أرباح المعاملات المحصلة" : "انقر لعرض تفاصيل الفواتير المحصلة",
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: TfcColors.success.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: TfcColors.success.withValues(alpha: 0.15)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle_outline, color: TfcColors.success, size: 28),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isAdmin ? "صافي أرباح محصلة فعلياً" : "محصل",
                                        style: const TextStyle(color: TfcColors.outline, fontSize: 12),
                                      ),
                                      const SizedBox(height: 4),
                                      Text("${_fmt(_collectedCommission)} ج.م", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: TfcColors.success)),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.arrow_forward_ios, size: 12, color: TfcColors.outline),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (!isMobile) const SizedBox(width: 16),
                    if (isMobile) const SizedBox(height: 12),
                    // Uncollected Panel
                    Expanded(
                      flex: isMobile ? 0 : 1,
                      child: InkWell(
                        onTap: () => _showDetailsDialog(
                          title: isAdmin ? "تفاصيل الأرباح غير المحصلة" : "تفاصيل الفواتير غير المحصلة",
                          ops: _myUncollectedOps,
                          isCollected: false,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        child: Tooltip(
                          message: isAdmin ? "انقر لعرض تفاصيل العمليات غير المحصلة بعد" : "انقر لعرض تفاصيل الفواتير غير المحصلة وأسباب المعاملة المعلقة",
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.orangeAccent.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.15)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.hourglass_bottom, color: Colors.orangeAccent, size: 28),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isAdmin ? "أرباح غير محصلة" : "غير محصل",
                                        style: const TextStyle(color: TfcColors.outline, fontSize: 12),
                                      ),
                                      const SizedBox(height: 4),
                                      Text("${_fmt(_uncollectedCommission)} ج.م", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.orangeAccent)),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.arrow_forward_ios, size: 12, color: TfcColors.outline),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardStatusBreakdownWidget extends StatefulWidget {
  final List<ClientModel> visibleClients;
  final Function(String) onViewClient;

  const _DashboardStatusBreakdownWidget({
    required this.visibleClients,
    required this.onViewClient,
  });

  @override
  State<_DashboardStatusBreakdownWidget> createState() =>
      __DashboardStatusBreakdownWidgetState();
}

class __DashboardStatusBreakdownWidgetState
    extends State<_DashboardStatusBreakdownWidget> {
  static const Map<String, Map<String, dynamic>> _statusMeta = {
    'pending': {
      'label': 'قيد الانتظار',
      'icon': Icons.hourglass_empty,
      'color': Colors.amber,
    },
    'iscore_inquiry': {
      'label': 'استعلام أي سكور',
      'icon': Icons.search,
      'color': Colors.cyan,
    },
    'preparing_documents': {
      'label': 'تحضير الأوراق',
      'icon': Icons.folder_open,
      'color': Colors.blueAccent,
    },
    'under_review': {
      'label': 'قيد الدراسة والمراجعة',
      'icon': Icons.fact_check_outlined,
      'color': Colors.purpleAccent,
    },
    'at_bank': {
      'label': 'في البنك',
      'icon': Icons.account_balance,
      'color': Colors.orangeAccent,
    },
    'approved': {
      'label': 'موافق عليه',
      'icon': Icons.check_circle_outline,
      'color': TfcColors.success,
    },
    'rejected': {
      'label': 'مرفوض',
      'icon': Icons.cancel_outlined,
      'color': Colors.redAccent,
    },
  };

  @override
  Widget build(BuildContext context) {
    final totalCount = widget.visibleClients.length;

    // Map each status to list of clients
    final Map<String, List<ClientModel>> statusClientsMap = {};
    for (var key in _statusMeta.keys) {
      statusClientsMap[key] = [];
    }
    for (var client in widget.visibleClients) {
      if (statusClientsMap.containsKey(client.status)) {
        statusClientsMap[client.status]!.add(client);
      } else {
        // Fallback for unexpected status string
        statusClientsMap['pending']?.add(client);
      }
    }

    return GlassCard(
      padding: const EdgeInsets.all(20),
      borderRadius: 16,
      borderColor: TfcColors.primary.withValues(alpha: 0.15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            textDirection: TextDirection.rtl,
            children: [
              const Row(
                textDirection: TextDirection.rtl,
                children: [
                  Icon(Icons.pie_chart_outline,
                      color: TfcColors.primary, size: 22),
                  SizedBox(width: 8),
                  Text(
                    "توزيع حالات الطلبات الحالية",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: TfcColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: TfcColors.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  "إجمالي الطلبات: $totalCount",
                  style: const TextStyle(
                    color: TfcColors.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final isMobile = constraints.maxWidth < 600;
              final isTablet =
                  constraints.maxWidth >= 600 && constraints.maxWidth < 1000;
              final crossAxisCount = isMobile ? 2 : (isTablet ? 3 : 4);

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: isMobile ? 8 : 12,
                  mainAxisSpacing: isMobile ? 8 : 12,
                  childAspectRatio: isMobile ? 1.6 : 2.2,
                ),
                itemCount: _statusMeta.keys.length,
                itemBuilder: (context, index) {
                  final statusKey = _statusMeta.keys.elementAt(index);
                  final meta = _statusMeta[statusKey]!;
                  final clients = statusClientsMap[statusKey] ?? [];
                  final count = clients.length;
                  final percentage = totalCount > 0
                      ? ((count / totalCount) * 100).toStringAsFixed(1)
                      : "0.0";
                  final Color color = meta['color'] as Color;

                  return InteractiveHoverCard(
                    onTap: () => _showStatusClientsDialog(
                      context,
                      meta['label'] as String,
                      color,
                      clients,
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: color.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            textDirection: TextDirection.rtl,
                            children: [
                              Row(
                                textDirection: TextDirection.rtl,
                                children: [
                                  Icon(meta['icon'] as IconData,
                                      color: color, size: 18),
                                  const SizedBox(width: 6),
                                  Text(
                                    meta['label'] as String,
                                    style: TextStyle(
                                      color: color,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                              Icon(Icons.touch_app_outlined,
                                  color: color.withValues(alpha: 0.5), size: 14),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            textDirection: TextDirection.rtl,
                            children: [
                              Row(
                                textBaseline: TextBaseline.alphabetic,
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                children: [
                                  Text(
                                    "$count",
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color: color,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Text(
                                    "طلب",
                                    style: TextStyle(
                                        fontSize: 10, color: Colors.white60),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  "%$percentage",
                                  style: TextStyle(
                                    color: color,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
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
      ),
    );
  }

  void _showStatusClientsDialog(
    BuildContext context,
    String statusTitle,
    Color statusColor,
    List<ClientModel> clients,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: MediaQuery.of(context).size.width > 600 ? 500 : MediaQuery.of(context).size.width * 0.92,
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
          child: GlassCard(
            padding: const EdgeInsets.all(20),
            borderRadius: 16,
            borderColor: statusColor.withValues(alpha: 0.4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  textDirection: TextDirection.rtl,
                  children: [
                    Row(
                      textDirection: TextDirection.rtl,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          "عملاء حالة: $statusTitle",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white60),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const Divider(color: Colors.white10),
                const SizedBox(height: 8),
                if (clients.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Center(
                      child: Text(
                        "لا يوجد عملاء حالياً في حالة ($statusTitle)",
                        style: const TextStyle(color: TfcColors.outline),
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: clients.length,
                      separatorBuilder: (ctx, i) =>
                          const Divider(color: Colors.white10, height: 1),
                      itemBuilder: (ctx, index) {
                        final client = clients[index];
                        final int daysInState = DateTime.now().difference(client.createdAt).inDays;
                        final Color slaColor = daysInState <= 2
                            ? const Color(0xFF10B981)
                            : (daysInState <= 7 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444));
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          title: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: slaColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: slaColor.withValues(alpha: 0.5)),
                                ),
                                child: Text(
                                  "$daysInState يوم",
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: slaColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  client.fullName,
                                  textAlign: TextAlign.right,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Text(
                            "الهاتف: ${client.phoneNumber} | المبلغ: ${client.requestedAmount.toStringAsFixed(0)} ج.م",
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 11,
                              color: TfcColors.outline,
                            ),
                          ),
                          leading: const Icon(
                            Icons.arrow_back_ios_new,
                            size: 14,
                            color: TfcColors.primary,
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              client.representativeName ?? "غير محدد",
                              style: const TextStyle(
                                  fontSize: 10, color: Colors.white70),
                            ),
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            widget.onViewClient(client.id);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
}
}
