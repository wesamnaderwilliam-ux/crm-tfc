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

import 'neumorphism_extensions.dart';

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
              NeumorphismCard(
                child: Container(
                  height: 110,
                  decoration: BoxDecoration(
                    color: TfcColors.surfaceDim,
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: NeumorphismCard(
                  child: SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    child: Column(
                      children: List.generate(
                        4,
                        (_) => NeumorphismCard(
                          child: Container(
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
      final matchesSearch = client.fullName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          client.nationalId.contains(_searchQuery) ||
          client.phoneNumber.contains(_searchQuery) ||
          (client.secondaryPhoneNumber ?? '').contains(_searchQuery);

      final matchesStatus = _selectedStatus == "all" || client.status == _selectedStatus;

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

    // Swipable sections for mobile/desktop
    final PageController _pageController = PageController();
    final List<Widget> sectionWidgets = [
      _buildKpiSection(context, totalRequestedAmount, approvedAmount, averageCreditScore, pendingCount, visibleClients.length),
      _buildQuickActionsSection(context, permissions, isModern),
      _buildFollowUpsSection(context, visibleClients, themeMode),
      _buildStatusDistributionSection(context, visibleClients, themeMode),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(
        builder: (context, screenConstraints) {
          final isMobile = screenConstraints.maxWidth < 600;

          return Column(
            children: [
              // Header Page Title
              _buildHeader(context, authState, themeMode, isMobile),

              // Swipable sections
              Expanded(
                child: NeumorphismCard(
                  child: SwipableClientSections(
                    itemCount: sectionWidgets.length,
                    controller: _pageController,
                    onPageChanged: (index) {
                      // Handle page change
                    },
                    builder: (index) => sectionWidgets[index],
                    mobileView: isMobile,
                  ),
                ),
              ),
              
              // Desktop: additional navigation hint
              if (!isMobile) ...[
                const SizedBox(height: 16),
                NeumorphismCard(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        "التنقل بين الأقسام:",
                        style: TextStyle(color: TfcColors.outline, fontSize: 12),
                      ),
                      const SizedBox(width: 8),
                      ...List.generate(sectionWidgets.length, (index) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
                        child: Chip(
                          label: Text("${index + 1}"),
                          backgroundColor: NeumorphismColors.darkSurface,
                          side: BorderSide(
                            color: NeumorphismColors.darkAccent,
                          ),
                        ),
                      )),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  // Header builder
  Widget _buildHeader(BuildContext context, dynamic authState, AppThemeMode themeMode, bool isMobile) {
    return NeumorphismCard(
      color: TfcColors.surfaceDim,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 10 : 14,
          vertical: isMobile ? 8 : 10,
        ),
        child: Row(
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
      ),
    );
  }

  // KPI Section with Neumorphism style
  Widget _buildKpiSection(
    BuildContext context,
    double totalRequestedAmount,
    double approvedAmount,
    double averageCreditScore,
    int pendingCount,
    int totalClients,
  ) {
    return NeumorphismCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header title
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                const Icon(
                  Icons.dashboard,
                  color: NeumorphismColors.darkAccent,
                  size: 24,
                ),
                const SizedBox(width: 12),
                const Text(
                  "الإحصائيات المالية",
                  style: TextStyle(
                    color: TfcColors.primary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          
          // KPI Cards in a row with Neumorphism style
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNeumorphicKpiCard(
                title: "إجمالي التمويل المطلوب",
                value: "${_formatMoney(totalRequestedAmount)} ج.م",
                icon: Icons.account_balance_wallet_rounded,
                color: NeumorphismColors.darkSurface,
              ),
              _buildNeumorphicKpiCard(
                title: "التمويلات المعتمدة",
                value: "${_formatMoney(approvedAmount)} ج.م",
                icon: Icons.check_circle_rounded,
                color: NeumorphismColors.darkAccent,
              ),
              _buildNeumorphicKpiCard(
                title: "متوسط الآي سكور",
                value: "${averageCreditScore.toStringAsFixed(0)} / 850",
                icon: Icons.speed_rounded,
                color: NeumorphismColors.darkBackground,
              ),
              _buildNeumorphicKpiCard(
                title: "الطلبات المعلقة",
                value: "$pendingCount طلب",
                icon: Icons.hourglass_top_rounded,
                color: const Color(0xFFF59E0B),
              ),
            ],
          ),
          
          const SizedBox(height: 16),
          
          // Client count
          NeumorphismCard(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.person_outline,
                    color: TfcColors.outline,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "إجمالي العملاء: $totalClients",
                    style: const TextStyle(
                      color: TfcColors.outline,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Build a Neumorphism KPI card
  Widget _buildNeumorphicKpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return NeumorphismCard(
      color: color,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: Colors.white70, size: 20),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Quick Actions Section
  Widget _buildQuickActionsSection(
    BuildContext context,
    dynamic permissions,
    bool isModern,
  ) {
    return NeumorphismCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              "إجراءات سريعة",
              style: TextStyle(
                color: TfcColors.primary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildQuickActionButton(
                  context,
                  label: "عميل جديد",
                  icon: Icons.person_add_rounded,
                  color: NeumorphismColors.darkSurface,
                  onTap: () {},
                ),
                _buildQuickActionButton(
                  context,
                  label: "التوزيعات",
                  icon: Icons.account_tree_rounded,
                  color: NeumorphismColors.darkAccent,
                  onTap: () {},
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildQuickActionButton(
                  context,
                  label: "العمليات",
                  icon: Icons.settings_suggest_rounded,
                  color: const Color(0xFFF59E0B),
                  onTap: () {},
                ),
                _buildQuickActionButton(
                  context,
                  label: "البنوك",
                  icon: Icons.account_balance_rounded,
                  color: const Color(0xFFA855F7),
                  onTap: () {},
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Build a quick action button with Neumorphism style
  Widget _buildQuickActionButton({
    required BuildContext context,
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return NeumorphismButton(
      text: label,
      onPressed: onTap,
      color: color,
      textColor: Colors.white,
    );
  }

  // Format money
  String _formatMoney(double value) {
    if (value >= 1000000) {
      return "${(value / 1000000).toStringAsFixed(2)}M";
    }
    if (value >= 1000) {
      return "${(value / 1000).toStringAsFixed(0)}K";
    }
    return value.toStringAsFixed(0);
  }

  // Follow-ups Section
  Widget _buildFollowUpsSection(
    BuildContext context,
    List<ClientModel> visibleClients,
    AppThemeMode themeMode,
  ) {
    // Collect follow-ups
    final Map<String, Map<String, dynamic>> resolvedFollowUps = {};
    for (var client in visibleClients) {
      for (var log in client.history) {
        if (log.logType == 'follow_up' && log.followUpDate != null) {
          final dateKey = "${log.followUpDate!.year}-${log.followUpDate!.month}-${log.followUpDate!.day}";
          final uniqueKey = "${client.id}_$dateKey";
          final existing = resolvedFollowUps[uniqueKey];
          if (existing == null || log.createdAt.isAfter((existing['log'] as InteractionLogModel).createdAt)) {
            resolvedFollowUps[uniqueKey] = {'client': client, 'log': log};
          }
        }
      }
    }

    final allFollowUps = resolvedFollowUps.values.toList();
    allFollowUps.sort((a, b) {
      final logA = a['log'] as InteractionLogModel;
      final logB = b['log'] as InteractionLogModel;
      final dateA = logA.followUpDate ?? logA.createdAt;
      final dateB = logB.followUpDate ?? logB.createdAt;
      return dateB.compareTo(dateA);
    });

    final now = DateTime.now();
    final dayAfterTomorrowStart = DateTime(now.year, now.month, now.day).add(const Duration(days: 2));

    final pendingFollowUps = allFollowUps.where((f) {
      final log = f['log'] as InteractionLogModel;
      if (log.followUpStatus == 'completed') return false;
      if (log.followUpDate == null) return false;
      return log.followUpDate!.isBefore(dayAfterTomorrowStart);
    }).toList();

    return NeumorphismCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              textDirection: TextDirection.rtl,
              children: [
                Container(
                  width: 3,
                  height: 18,
                  decoration: BoxDecoration(
                    color: themeMode.isTheme4 ? const Color(0xFFE5B842) : (isModern ? const Color(0xFFD4AF37) : TfcColors.primary),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  "المتابعات العاجلة (${pendingFollowUps.length} تتطلب إجراء اليوم/غداً)",
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...pendingFollowUps.map((item) {
              final log = item['log'] as InteractionLogModel;
              final client = item['client'] as ClientModel;
              final isPending = log.followUpStatus != 'completed';
              final isOverdue = isPending && log.followUpDate != null && log.followUpDate!.isBefore(DateTime.now());

              return NeumorphismCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    textDirection: TextDirection.rtl,
                    children: [
                      // Client name
                      Expanded(
                        child: Text(
                          client.fullName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      // Status indicator
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isPending
                              ? (isOverdue ? Colors.redAccent.withValues(alpha: 0.15) : Colors.orangeAccent.withValues(alpha: 0.12))
                              : const Color(0xFF10B981).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          isPending ? (isOverdue ? "⚠ متأخرة" : "⏳ معلقة") : "✓ منجزة",
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isPending ? (isOverdue ? Colors.redAccent : Colors.orangeAccent) : const Color(0xFF10B981),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ],
        ),
      ),
    );
  }

  // Status Distribution Section
  Widget _buildStatusDistributionSection(
    BuildContext context,
    List<ClientModel> visibleClients,
    AppThemeMode themeMode,
  ) {
    // Map each status to list of clients
    final Map<String, List<ClientModel>> statusClientsMap = {};
    final statusMetas = {
      'pending': {'label': 'قيد الانتظار', 'icon': Icons.hourglass_empty, 'color': Colors.amber},
      'iscore_inquiry': {'label': 'استعلام أي سكور', 'icon': Icons.search, 'color': Colors.cyan},
      'preparing_documents': {'label': 'تحضير الأوراق', 'icon': Icons.folder_open, 'color': Colors.blueAccent},
      'under_review': {'label': 'قيد الدراسة والمراجعة', 'icon': Icons.fact_check_outlined, 'color': Colors.purpleAccent},
      'at_bank': {'label': 'في البنك', 'icon': Icons.account_balance, 'color': Colors.orangeAccent},
      'approved': {'label': 'موافق عليه', 'icon': Icons.check_circle_outline, 'color': TfcColors.success},
      'rejected': {'label': 'مرفوض', 'icon': Icons.cancel_outlined, 'color': Colors.redAccent},
    };

    for (var key in statusMetas.keys) {
      statusClientsMap[key] = [];
    }
    for (var client in visibleClients) {
      if (statusClientsMap.containsKey(client.status)) {
        statusClientsMap[client.status]!.add(client);
      } else {
        statusClientsMap['pending']?.add(client);
      }
    }

    return NeumorphismCard(
      child: Padding(
        padding: const EdgeInsets.all(20),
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
                    Icon(Icons.pie_chart_outline, color: TfcColors.primary, size: 22),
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
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: TfcColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: TfcColors.primary.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    "إجمالي الطلبات: ${visibleClients.length}",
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
            ...statusMetas.keys.map((statusKey) {
              final meta = statusMetas[statusKey]!;
              final clients = statusClientsMap[statusKey] ?? [];
              final count = clients.length;
              final percentage = visibleClients.isNotEmpty
                  ? ((count / visibleClients.length) * 100).toStringAsFixed(1)
                  : "0.0";

              return NeumorphismCard(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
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
                              Icon(meta['icon'] as IconData, color: meta['color'] as Color, size: 18),
                              const SizedBox(width: 6),
                              Text(
                                meta['label'] as String,
                                style: TextStyle(
                                  color: meta['color'] as Color,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          Icon(Icons.touch_app_outlined, color: (meta['color'] as Color).withValues(alpha: 0.5), size: 14),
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
                                  color: meta['color'] as Color,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Text(
                                "طلب",
                                style: TextStyle(fontSize: 10, color: Colors.white60),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: (meta['color'] as Color).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              "%$percentage",
                              style: TextStyle(
                                color: meta['color'] as Color,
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
            }).toList(),
          ],
        ),
      ),
    );
  }

  // Wallet Section
  Widget _buildWalletSection(
    BuildContext context,
    dynamic authState,
    List<ClientModel> visibleClients,
    AppThemeMode themeMode,
  ) {
    // This would be similar to the original wallet section but with neumorphism
    return NeumorphismCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 3,
                  height: 18,
                  decoration: BoxDecoration(
                    color: NeumorphismColors.darkAccent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  "المحفظة المالية",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: TfcColors.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Placeholder for wallet info
            Text(
              "سيتم عرض تفاصيل المحفظة المالية هنا",
              style: TextStyle(color: TfcColors.outline, fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ],
        ),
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
          ),
      };