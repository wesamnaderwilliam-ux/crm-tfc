import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../providers/theme_provider.dart';
import '../../models/client_model.dart';
import '../../providers/auth_provider.dart';
import '../../core/utils/client_visibility_helper.dart';
import '../../providers/employees_provider.dart';
import '../../providers/client_provider.dart';
import '../../providers/permissions_provider.dart';

/// Prototype Dashboard - Working demo of the new design
/// Run this by temporarily changing main.dart home to: const DashboardPrototype()
class DashboardPrototype extends ConsumerStatefulWidget {
  const DashboardPrototype({super.key});

  @override
  ConsumerState<DashboardPrototype> createState() => _DashboardPrototypeState();
}

class _DashboardPrototypeState extends ConsumerState<DashboardPrototype> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";
  String _selectedStatus = "all";

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final permissions = ref.watch(permissionsProvider)[authState.role] ??
        RolePermissions.fromDefaults(authState.role);
    final clientState = ref.watch(clientProvider);
    final employeesState = ref.watch(employeesProvider);
    final themeMode = ref.watch(themeProvider);
    final isModern = themeMode.isModern;

    if (clientState.isLoading) {
      return const Center(child: CircularProgressIndicator(color: TfcColors.primary));
    }

    // Filter clients
    final visibleClients = ClientVisibilityHelper.filterClients(
      clients: clientState.clients,
      authState: authState,
      allEmployees: employeesState.employees,
    );

    final filteredClients = visibleClients.where((client) {
      final matchesSearch = client.fullName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          client.nationalId.contains(_searchQuery) ||
          client.phoneNumber.contains(_searchQuery) ||
          (client.secondaryPhoneNumber ?? '').contains(_searchQuery);
      final matchesStatus = _selectedStatus == "all" || client.status == _selectedStatus;
      return matchesSearch && matchesStatus;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    // Calculate metrics
    double totalRequestedAmount = 0;
    double approvedAmount = 0;
    double averageCreditScore = 0;
    int pendingCount = 0;

    if (visibleClients.isNotEmpty) {
      double totalCredit = 0;
      for (var c in visibleClients) {
        if (c.status != 'rejected') totalRequestedAmount += c.requestedAmount;
        totalCredit += c.creditScore;
        if (c.status == 'approved') {
          approvedAmount += c.requestedAmount;
        } else if (c.status == 'pending') pendingCount++;
      }
      averageCreditScore = totalCredit / visibleClients.length;
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth < 600;
          final isTablet = constraints.maxWidth >= 600 && constraints.maxWidth < 1100;

          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 12 : 16,
              vertical: isMobile ? 10 : 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ============================================================
                // HEADER WITH THEME TOGGLE
                // ============================================================
                _buildHeader(context, authState, themeMode, isMobile, isModern),
                SizedBox(height: isMobile ? 12 : 16),

                // ============================================================
                // HERO SECTION
                // ============================================================
                _buildHeroSection(
                  context,
                  authState,
                  totalRequestedAmount,
                  approvedAmount,
                  averageCreditScore,
                  pendingCount,
                  visibleClients.length,
                  themeMode,
                  isMobile,
                  isModern,
                ),
                SizedBox(height: isMobile ? 16 : 20),

                // ============================================================
                // QUICK ACTIONS GRID
                // ============================================================
                _buildQuickActionsGrid(context, themeMode, isMobile, isTablet, isModern),
                SizedBox(height: isMobile ? 16 : 20),

                // ============================================================
                // MAIN CONTENT ROW (Follow-ups + Status/Wallet)
                // ============================================================
                if (isMobile) ...[
                  _buildFollowUpsSection(context, visibleClients, themeMode, isMobile, isModern),
                  const SizedBox(height: 16),
                  _buildStatusDistributionSection(context, visibleClients, themeMode, isMobile, isModern),
                  const SizedBox(height: 16),
                  _buildWalletSection(context, authState, visibleClients, themeMode, isMobile, isModern),
                ] else ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          children: [
                            _buildFollowUpsSection(context, visibleClients, themeMode, isMobile, isModern),
                            const SizedBox(height: 16),
                            _buildRecentClientsSection(context, filteredClients, themeMode, isMobile, isModern),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 2,
                        child: Column(
                          children: [
                            _buildStatusDistributionSection(context, visibleClients, themeMode, isMobile, isModern),
                            const SizedBox(height: 16),
                            _buildWalletSection(context, authState, visibleClients, themeMode, isMobile, isModern),
                            const SizedBox(height: 16),
                            _buildTargetPerformanceSection(context, authState, themeMode, isMobile, isModern),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],

                SizedBox(height: isMobile ? 20 : 24),
              ],
            ),
          );
        },
      ),
    );
  }

  // ========================================================================
  // HEADER
  // ========================================================================
  Widget _buildHeader(BuildContext context, dynamic authState, AppThemeMode themeMode, bool isMobile, bool isModern) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      textDirection: TextDirection.rtl,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                themeMode.isTheme4
                    ? "لوحة التحكم المالية (ثيم 4 - أوبسيديان جولد) 👑"
                    : (themeMode.isTheme3
                        ? "لوحة التحكم المالية (ثيم 3 - النموذج الكامل) 💎"
                        : (isModern ? "لوحة التحكم المالية (مودرن) ✨" : "لوحة التحكم المالية (كلاسيك) 🏛️")),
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
                "مرحباً بك، ${authState.fullName} • ${DateTime.now().hour < 12 ? 'صباح الخير' : 'مساء الخير'} ☀️",
                style: TextStyle(
                  color: isModern ? const Color(0xFF94A3B8) : TfcColors.outline,
                  fontSize: isMobile ? 11 : 13,
                ),
              ),
            ],
          ),
        ),
        Row(
          children: [
            // Theme Toggle
            Tooltip(
              message: "تبديل المظهر (1. كلاسيك / 2. مودرن / 3. ثيم 3 / 4. ثيم 4)",
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  final notifier = ref.read(themeProvider.notifier);
                  if (themeMode == AppThemeMode.defaultTheme) {
                    notifier.setTheme(AppThemeMode.modernTheme);
                  } else if (themeMode == AppThemeMode.modernTheme) {
                    notifier.setTheme(AppThemeMode.prototypeTheme);
                  } else if (themeMode == AppThemeMode.prototypeTheme) {
                    notifier.setTheme(AppThemeMode.obsidianTheme);
                  } else {
                    notifier.setTheme(AppThemeMode.defaultTheme);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: themeMode.isTheme4
                        ? const Color(0xFFE5B842).withValues(alpha: 0.20)
                        : (isModern
                            ? const Color(0xFFD4AF37).withValues(alpha: 0.15)
                            : Colors.white.withValues(alpha: 0.08)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: themeMode.isTheme4
                          ? const Color(0xFFE5B842).withValues(alpha: 0.5)
                          : (isModern
                              ? const Color(0xFFD4AF37).withValues(alpha: 0.4)
                              : Colors.white12),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        themeMode.isTheme4
                            ? Icons.workspace_premium_rounded
                            : (themeMode.isTheme3
                                ? Icons.diamond_rounded
                                : (isModern ? Icons.auto_awesome_rounded : Icons.layers_outlined)),
                        color: themeMode.isTheme4
                            ? const Color(0xFFE5B842)
                            : (themeMode.isTheme3
                                ? const Color(0xFF10B981)
                                : (isModern ? const Color(0xFFD4AF37) : const Color(0xFF00CEC9))),
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        themeMode.isTheme4
                            ? "ثيم 4 👑"
                            : (themeMode.isTheme3
                                ? "ثيم 3 💎"
                                : (isModern ? "مودرن ✨" : "كلاسيك 🏛️")),
                        style: TextStyle(
                          color: themeMode.isTheme4
                              ? const Color(0xFFE5B842)
                              : (themeMode.isTheme3
                                  ? const Color(0xFF10B981)
                                  : (isModern ? const Color(0xFFD4AF37) : Colors.white70)),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Refresh
            IconButton(
              icon: Icon(
                Icons.refresh,
                color: isModern ? const Color(0xFF00E5FF) : TfcColors.primary,
              ),
              tooltip: "تحديث البيانات",
              onPressed: () {
                final authState = ref.read(authProvider);
                ref.read(clientProvider.notifier).fetchClients(bankEmployeeId: authState.bankEmployeeId);
                // ref.read(prospectsProvider.notifier).fetchProspects(); // TODO: uncomment when prospects provider is available
                ref.read(employeesProvider.notifier).fetchEmployees();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("جاري تحديث جميع البيانات... ✅", textAlign: TextAlign.right),
                    duration: Duration(seconds: 2),
                    backgroundColor: Color(0xFF00CEC9),
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  // ========================================================================
  // HERO SECTION
  // ========================================================================
  Widget _buildHeroSection(
    BuildContext context,
    dynamic authState,
    double totalRequested,
    double approved,
    double avgCreditScore,
    int pendingCount,
    int totalClients,
    AppThemeMode themeMode,
    bool isMobile,
    bool isModern,
  ) {
    final isTheme4 = themeMode.isTheme4;
    final primaryGold = isTheme4 ? const Color(0xFFE5B842) : const Color(0xFFD4AF37);
    final primaryCyan = isModern ? const Color(0xFF00E5FF) : TfcColors.primary;
    final primaryGreen = isModern ? const Color(0xFF10B981) : TfcColors.success;

    return Container(
      padding: EdgeInsets.all(isMobile ? 16 : 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(isTheme4 ? 22 : 18),
        border: Border.all(
          color: isTheme4
              ? primaryGold.withValues(alpha: 0.35)
              : (isModern ? primaryGold.withValues(alpha: 0.26) : primaryCyan.withValues(alpha: 0.25)),
          width: isTheme4 ? 1.2 : 1,
        ),
        gradient: isTheme4
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF181A22), Color(0xFF111318)],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  primaryGold.withValues(alpha: isModern ? 0.16 : 0.12),
                  isModern ? const Color(0xFF171C26) : TfcColors.surfaceContainerHigh,
                  isModern ? const Color(0xFF12161E) : TfcColors.surfaceContainer,
                ],
              ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isTheme4 ? 0.55 : 0.3),
            blurRadius: isTheme4 ? 20 : 12,
            offset: const Offset(0, 8),
          ),
          if (isTheme4)
            BoxShadow(
              color: primaryGold.withValues(alpha: 0.08),
              blurRadius: 15,
              spreadRadius: -2,
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Row: Avatar + Name + Badges
          Row(
            children: [
              Container(
                width: isMobile ? 48 : 56,
                height: isMobile ? 48 : 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: primaryGold, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: primaryGold.withValues(alpha: 0.35),
                      blurRadius: 10,
                    ),
                  ],
                  gradient: RadialGradient(
                    colors: [primaryGold, isTheme4 ? const Color(0xFF15130D) : const Color(0xFF1A1608)],
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  authState.fullName.isNotEmpty ? authState.fullName[0] : "T",
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 22),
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
                    Text(
                      "استشاري تمويل أول • $totalClients عميل نشط",
                      style: TextStyle(color: primaryGold, fontWeight: FontWeight.w600, fontSize: 11),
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
          const SizedBox(height: 16),

          // KPI Row
          Wrap(
            spacing: isMobile ? 10 : 16,
            runSpacing: 12,
            children: [
              _buildHeroKpi(
                "إجمالي التمويل الجاري",
                _formatMoneyCompact(totalRequested),
                Icons.account_balance_wallet_rounded,
                primaryCyan,
                "+12% ↗",
                true,
              ),
              _buildHeroKpi(
                "المعتمد هذا الشهر",
                _formatMoneyCompact(approved),
                Icons.check_circle_rounded,
                primaryGreen,
                "+8% ↗",
                true,
              ),
              _buildHeroKpi(
                "متوسط الآي سكور",
                "${avgCreditScore.toStringAsFixed(0)} / 850",
                Icons.speed_rounded,
                primaryGold,
                _getCreditScoreLabel(avgCreditScore.round()),
                avgCreditScore >= 700,
              ),
              _buildHeroKpi(
                "المتابعات المعلقة",
                "$pendingCount طلب",
                Icons.hourglass_top_rounded,
                const Color(0xFFF59E0B),
                pendingCount > 5 ? "⚠ تحتاج إجراء" : "ممتاز",
                pendingCount <= 5,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Progress Rings Row
          Row(
            children: [
              Expanded(
                child: _buildMiniProgressRing(
                  progress: 0.68,
                  label: "تارجت الشهر",
                  value: "${_formatMoneyCompact(8500000)} من ${_formatMoneyCompact(12500000)}",
                  color: primaryGold,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMiniProgressRing(
                  progress: 0.82,
                  label: "نسبة الاعتماد",
                  value: "41 من 50 طلب معتمد",
                  color: primaryGreen,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroKpi(String label, String value, IconData icon, Color color, String delta, bool positive) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color, size: 20),
              if (delta.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: (positive ? Colors.green : Colors.red).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    delta,
                    style: TextStyle(
                      color: positive ? Colors.green : Colors.red,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniProgressRing({
    required double progress,
    required String label,
    required String value,
    required Color color,
  }) {
    const double size = 56;
    const double stroke = 5;
    const double radius = (size - stroke) / 2;
    const circumference = 2 * 3.14159 * radius;
    final dashOffset = circumference * (1 - progress.clamp(0.0, 1.0));

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(size, size),
                  painter: _RingPainter(
                    strokeWidth: stroke,
                    radius: radius,
                    bgColor: Colors.white.withValues(alpha: 0.08),
                    progressColor: color,
                    progress: progress,
                  ),
                ),
                Text(
                  '${(progress * 100).round()}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================================
  // QUICK ACTIONS GRID
  // ========================================================================
  Widget _buildQuickActionsGrid(BuildContext context, AppThemeMode themeMode, bool isMobile, bool isTablet, bool isModern) {
    final actions = [
      _QuickActionItem("عميل جديد", Icons.person_add_rounded, const Color(0xFF00E5FF), () {}),
      _QuickActionItem("التوزيعات", Icons.account_tree_rounded, const Color(0xFF10B981), () {}),
      _QuickActionItem("العمليات", Icons.settings_suggest_rounded, const Color(0xFFF59E0B), () {}),
      _QuickActionItem("البنوك", Icons.account_balance_rounded, const Color(0xFFA855F7), () {}),
      _QuickActionItem("التقارير", Icons.analytics_rounded, const Color(0xFFD4AF37), () {}),
      _QuickActionItem("المساعد الذكي", Icons.psychology_rounded, const Color(0xFFEC4899), () {}),
    ];

    int crossAxisCount = isMobile ? 3 : (isTablet ? 3 : 6);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "إجراءات سريعة",
            style: TextStyle(
              color: themeMode.isTheme4 ? const Color(0xFFE5B842) : (isModern ? const Color(0xFFD4AF37) : TfcColors.primary),
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.0,
            ),
            itemCount: actions.length,
            itemBuilder: (context, index) => _buildQuickActionTile(actions[index], themeMode, isModern),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionTile(_QuickActionItem action, AppThemeMode themeMode, bool isModern) {
    return InkWell(
      onTap: action.onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: action.color.withValues(alpha: 0.2)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: action.color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
                border: Border.all(color: action.color.withValues(alpha: 0.3)),
              ),
              child: Icon(action.icon, color: action.color, size: 22),
            ),
            const SizedBox(height: 8),
            Text(
              action.label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  // ========================================================================
  // FOLLOW-UPS SECTION
  // ========================================================================
  Widget _buildFollowUpsSection(
    BuildContext context,
    List<ClientModel> visibleClients,
    AppThemeMode themeMode,
    bool isMobile,
    bool isModern,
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

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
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
              const Spacer(),
              TextButton(
                onPressed: () => _showAllFollowUps(context, allFollowUps),
                child: Text(
                  "الكل ←",
                  style: TextStyle(
                    color: themeMode.isTheme4 ? const Color(0xFFE5B842) : (isModern ? const Color(0xFFD4AF37) : TfcColors.primary),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (pendingFollowUps.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  children: [
                    Icon(Icons.event_available, size: 48, color: Colors.white24),
                    SizedBox(height: 8),
                    Text("لا توجد متابعات عاجلة حالياً", style: TextStyle(color: Colors.white54)),
                  ],
                ),
              ),
            )
          else
            Column(
              children: pendingFollowUps.map((item) => _buildFollowUpCard(item, themeMode, isModern)).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildFollowUpCard(Map<String, dynamic> item, AppThemeMode themeMode, bool isModern) {
    final client = item['client'] as ClientModel;
    final log = item['log'] as InteractionLogModel;
    final isPending = log.followUpStatus != 'completed';
    final isOverdue = isPending && log.followUpDate != null && log.followUpDate!.isBefore(DateTime.now());
    final followUpDateStr = log.followUpDate != null
        ? "${log.followUpDate!.day}/${log.followUpDate!.month}/${log.followUpDate!.year}"
        : '-';
    final badgeText = client.fullName.isNotEmpty
        ? client.fullName.substring(0, client.fullName.length > 2 ? 2 : client.fullName.length).trim()
        : "?";

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isOverdue ? Colors.red.withValues(alpha: 0.04) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          // Badge Circle
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: isOverdue
                    ? [Colors.red.withValues(alpha: 0.3), Colors.red.withValues(alpha: 0.1)]
                    : [const Color(0xFFD4AF37).withValues(alpha: 0.25), const Color(0xFF00E5FF).withValues(alpha: 0.10)],
              ),
              border: Border.all(
                color: isOverdue ? Colors.red.withValues(alpha: 0.4) : const Color(0xFFD4AF37).withValues(alpha: 0.35),
                width: 1,
              ),
            ),
            child: Center(
              child: Text(
                badgeText,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isOverdue ? Colors.red : const Color(0xFFD4AF37),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  client.fullName,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: isPending
                            ? (isOverdue ? Colors.red.withValues(alpha: 0.15) : Colors.orange.withValues(alpha: 0.12))
                            : const Color(0xFF10B981).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isPending
                              ? (isOverdue ? Colors.red.withValues(alpha: 0.5) : Colors.orange.withValues(alpha: 0.4))
                              : const Color(0xFF10B981).withValues(alpha: 0.4),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        isPending ? (isOverdue ? "⚠ متأخرة" : "⏳ معلقة") : "✓ منجزة",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: isPending ? (isOverdue ? Colors.red : Colors.orange) : const Color(0xFF10B981),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      followUpDateStr,
                      style: TextStyle(
                        fontSize: 10,
                        color: isOverdue ? Colors.red : const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
                if (log.notes.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    log.notes,
                    style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Actions
          Column(
            children: [
              if (isPending)
                GestureDetector(
                  onTap: () {
                    // Mark completed
                  },
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF10B981).withValues(alpha: 0.12),
                      border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                    ),
                    child: const Icon(Icons.check, size: 14, color: Color(0xFF10B981)),
                  ),
                ),
              const SizedBox(height: 4),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.10),
                  border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.3)),
                ),
                child: const Icon(Icons.arrow_forward_ios, size: 12, color: Color(0xFF00E5FF)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showAllFollowUps(BuildContext context, List<Map<String, dynamic>> allFollowUps) {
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
        builder: (_, scrollController) => Column(
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                textDirection: TextDirection.rtl,
                children: [
                  const Text("كل المتابعات", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFFD4AF37))),
                  IconButton(icon: const Icon(Icons.close, color: Colors.white70), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
            ),
            const Divider(color: Colors.white10, height: 1),
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: allFollowUps.length,
                itemBuilder: (context, index) {
                  final item = allFollowUps[index];
                  final currentTheme = ref.read(themeProvider);
                  return _buildFollowUpCard(item, currentTheme, currentTheme.isModern);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ========================================================================
  // STATUS DISTRIBUTION SECTION
  // ========================================================================
  Widget _buildStatusDistributionSection(
    BuildContext context,
    List<ClientModel> visibleClients,
    AppThemeMode themeMode,
    bool isMobile,
    bool isModern,
  ) {
    const Map<String, Map<String, dynamic>> statusMeta = {
      'pending': {'label': 'قيد الانتظار', 'icon': Icons.hourglass_empty, 'color': Colors.amber},
      'iscore_inquiry': {'label': 'استعلام أي سكور', 'icon': Icons.search, 'color': Colors.cyan},
      'preparing_documents': {'label': 'تحضير الأوراق', 'icon': Icons.folder_open, 'color': Colors.blueAccent},
      'under_review': {'label': 'قيد الدراسة', 'icon': Icons.fact_check_outlined, 'color': Colors.purpleAccent},
      'at_bank': {'label': 'في البنك', 'icon': Icons.account_balance, 'color': Colors.orangeAccent},
      'approved': {'label': 'معتمد', 'icon': Icons.check_circle_outline, 'color': Color(0xFF10B981)},
      'rejected': {'label': 'مرفوض', 'icon': Icons.cancel_outlined, 'color': Colors.redAccent},
    };

    final totalCount = visibleClients.length;
    final Map<String, List<ClientModel>> statusClientsMap = {};
    for (var key in statusMeta.keys) {
      statusClientsMap[key] = [];
    }
    for (var client in visibleClients) {
      if (statusClientsMap.containsKey(client.status)) {
        statusClientsMap[client.status]!.add(client);
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            textDirection: TextDirection.rtl,
            children: [
              Row(
                textDirection: TextDirection.rtl,
                children: [
                  Icon(Icons.pie_chart_outline, color: themeMode.isTheme4 ? const Color(0xFFE5B842) : (isModern ? const Color(0xFFD4AF37) : TfcColors.primary), size: 20),
                  const SizedBox(width: 8),
                  const Text("توزيع حالات الطلبات", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (themeMode.isTheme4 ? const Color(0xFFE5B842) : (isModern ? const Color(0xFFD4AF37) : TfcColors.primary)).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: (themeMode.isTheme4 ? const Color(0xFFE5B842) : (isModern ? const Color(0xFFD4AF37) : TfcColors.primary)).withValues(alpha: 0.3)),
                ),
                child: Text("إجمالي: $totalCount", style: TextStyle(color: themeMode.isTheme4 ? const Color(0xFFE5B842) : (isModern ? const Color(0xFFD4AF37) : TfcColors.primary), fontWeight: FontWeight.bold, fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final isMob = constraints.maxWidth < 500;
              final crossAxisCount = isMob ? 2 : 4;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: isMob ? 1.5 : 2.0,
                ),
                itemCount: statusMeta.keys.length,
                itemBuilder: (context, index) {
                  final statusKey = statusMeta.keys.elementAt(index);
                  final meta = statusMeta[statusKey]!;
                  final clients = statusClientsMap[statusKey] ?? [];
                  final count = clients.length;
                  final percentage = totalCount > 0 ? ((count / totalCount) * 100).toStringAsFixed(1) : "0.0";
                  final Color color = meta['color'] as Color;

                  return InkWell(
                    onTap: () => _showStatusDialog(context, meta['label'] as String, color, clients),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: color.withValues(alpha: 0.2)),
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
                                  Icon(meta['icon'] as IconData, color: color, size: 16),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      meta['label'] as String,
                                      style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 11),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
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
                                  Text("$count", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
                                  const SizedBox(width: 2),
                                  const Text("طلب", style: TextStyle(fontSize: 9, color: Colors.white60)),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
                                child: Text("%$percentage", style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 10)),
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

  void _showStatusDialog(BuildContext context, String statusTitle, Color statusColor, List<ClientModel> clients) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: MediaQuery.of(context).size.width > 600 ? 500 : MediaQuery.of(context).size.width * 0.92,
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF16162A),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: statusColor.withValues(alpha: 0.4)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    textDirection: TextDirection.rtl,
                    children: [
                      Row(
                        textDirection: TextDirection.rtl,
                        children: [
                          Container(width: 10, height: 10, decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle)),
                          const SizedBox(width: 8),
                          Text("عملاء حالة: $statusTitle", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: statusColor)),
                        ],
                      ),
                      IconButton(icon: const Icon(Icons.close, color: Colors.white60), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                ),
                const Divider(color: Colors.white10),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: clients.length,
                    separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 1),
                    itemBuilder: (ctx, index) {
                      final client = clients[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        title: Text(client.fullName, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white), textDirection: TextDirection.rtl),
                        subtitle: Text("الهاتف: ${client.phoneNumber} | المبلغ: ${client.requestedAmount.toStringAsFixed(0)} ج.م", style: const TextStyle(fontSize: 11, color: Colors.white54), textDirection: TextDirection.rtl),
                        leading: const Icon(Icons.arrow_back_ios_new, size: 14, color: Color(0xFF00E5FF)),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(6)),
                          child: Text(client.representativeName ?? "غير محدد", style: const TextStyle(fontSize: 10, color: Colors.white70)),
                        ),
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

  // ========================================================================
  // WALLET SECTION
  // ========================================================================
  Widget _buildWalletSection(
    BuildContext context,
    dynamic authState,
    List<ClientModel> visibleClients,
    AppThemeMode themeMode,
    bool isMobile,
    bool isModern,
  ) {
    // Mock wallet data - in real app this comes from provider
    const double collected = 450000;
    const double uncollected = 245000;
    const double total = collected + uncollected;
    const double progress = total > 0 ? collected / total : 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: (themeMode.isTheme4 ? const Color(0xFFE5B842) : const Color(0xFFD4AF37)).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.account_balance_wallet_rounded, color: themeMode.isTheme4 ? const Color(0xFFE5B842) : const Color(0xFFD4AF37), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "المحفظة والعمولات",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: themeMode.isTheme4 ? const Color(0xFFE5B842) : const Color(0xFFD4AF37)),
                    ),
                    const Text(
                      "عمولاتك المستحقة بناءً على فواتير العمليات (10%)",
                      style: TextStyle(color: Colors.white54, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("إجمالي العمولات المستحقة", style: TextStyle(color: Colors.white54, fontSize: 10)),
                  const SizedBox(height: 2),
                  Text("${_formatMoney(total)} ج.م", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: Colors.white)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(8)),
                child: Text("${(progress * 100).round()}% محصل", style: TextStyle(color: themeMode.isTheme4 ? const Color(0xFFE5B842) : const Color(0xFFD4AF37), fontWeight: FontWeight.bold, fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Container(
              height: 8,
              color: Colors.white.withValues(alpha: 0.07),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: progress.clamp(0.0, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    gradient: LinearGradient(
                      colors: [
                        (themeMode.isTheme4 ? const Color(0xFFE5B842) : const Color(0xFFD4AF37)).withValues(alpha: 0.55),
                        themeMode.isTheme4 ? const Color(0xFFE5B842) : const Color(0xFFD4AF37),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Split metrics
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_formatMoney(collected), style: const TextStyle(color: Color(0xFF10B981), fontSize: 16, fontWeight: FontWeight.bold)),
                    const Text("محصلة", style: TextStyle(color: Colors.white54, fontSize: 10)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_formatMoney(uncollected), style: const TextStyle(color: Colors.orange, fontSize: 16, fontWeight: FontWeight.bold)),
                    const Text("قيد التحصيل", style: TextStyle(color: Colors.white54, fontSize: 10)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ========================================================================
  // TARGET PERFORMANCE SECTION
  // ========================================================================
  Widget _buildTargetPerformanceSection(
    BuildContext context,
    dynamic authState,
    AppThemeMode themeMode,
    bool isMobile,
    bool isModern,
  ) {
    // Mock target data
    const double targetAmount = 12500000;
    const double achievedAmount = 8500000;
    const int remainingDays = 12;
    const double remaining = targetAmount - achievedAmount;
    const double percent = (achievedAmount / targetAmount) * 100;
    const double dailyAvg = remaining / remainingDays;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            (themeMode.isTheme4 ? const Color(0xFFE5B842) : const Color(0xFF00E5FF)).withValues(alpha: 0.08),
            Colors.orange.withValues(alpha: 0.03),
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: (themeMode.isTheme4 ? const Color(0xFFE5B842) : const Color(0xFF00E5FF)).withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: (themeMode.isTheme4 ? const Color(0xFFE5B842) : const Color(0xFF00E5FF)).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.track_changes, color: themeMode.isTheme4 ? const Color(0xFFE5B842) : const Color(0xFF00E5FF), size: 22),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("مقياس الأهداف البيعية (تارجت الشهر الحالي)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white)),
                    Text("يحتوي على أهدافك الشخصية + أهداف فريقك بالتبعية", style: TextStyle(color: Colors.white54, fontSize: 10)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(8)),
                child: const Text("متبقي $remainingDays يوم", style: TextStyle(color: Colors.white54, fontSize: 10)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            children: [
              _buildStatColumn("الهدف البيعي", _formatMoney(targetAmount), Colors.white),
              _buildStatColumn("المحقق الفعلي", _formatMoney(achievedAmount), const Color(0xFF10B981)),
              _buildStatColumn("المتبقي", _formatMoney(remaining), remaining > 0 ? Colors.red : const Color(0xFF10B981)),
              Text(
                "${percent.toStringAsFixed(1)}%",
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 22,
                  color: percent >= 100 ? Color(0xFF10B981) : (percent >= 50 ? Colors.orange : Colors.red),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: const LinearProgressIndicator(
              value: percent / 100,
              backgroundColor: Colors.white10,
              color: percent >= 100 ? Color(0xFF10B981) : (percent >= 50 ? Colors.orange : Colors.red),
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text("المتوسط اليومي المطلوب: ", style: TextStyle(color: Colors.white54, fontSize: 10)),
              Text(
                remaining > 0 ? "${_formatMoney(dailyAvg)} ج.م / يوم" : "تم تحقيق الهدف! 🎉",
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  color: remaining > 0 ? Colors.orange : Color(0xFF10B981),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatColumn(String label, String value, Color valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
        Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: valueColor)),
      ],
    );
  }

  // ========================================================================
  // RECENT CLIENTS SECTION
  // ========================================================================
  Widget _buildRecentClientsSection(
    BuildContext context,
    List<ClientModel> filteredClients,
    AppThemeMode themeMode,
    bool isMobile,
    bool isModern,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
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
              const Text("أحدث العملاء", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
              const Spacer(),
              // Search
              SizedBox(
                width: isMobile ? 150 : 200,
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: InputDecoration(
                    hintText: "بحث...",
                    hintStyle: const TextStyle(color: Colors.white30, fontSize: 11),
                    prefixIcon: const Icon(Icons.search, size: 16, color: Colors.white30),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.04),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Status Filter
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedStatus,
                    dropdownColor: const Color(0xFF16162A),
                    items: const [
                      DropdownMenuItem(value: "all", child: Text("كل الحالات", style: TextStyle(fontSize: 11))),
                      DropdownMenuItem(value: "pending", child: Text("قيد الانتظار", style: TextStyle(fontSize: 11))),
                      DropdownMenuItem(value: "iscore_inquiry", child: Text("استعلام أي سكور", style: TextStyle(fontSize: 11))),
                      DropdownMenuItem(value: "preparing_documents", child: Text("تحضير الأوراق", style: TextStyle(fontSize: 11))),
                      DropdownMenuItem(value: "under_review", child: Text("قيد الدراسة", style: TextStyle(fontSize: 11))),
                      DropdownMenuItem(value: "at_bank", child: Text("في البنك", style: TextStyle(fontSize: 11))),
                      DropdownMenuItem(value: "approved", child: Text("معتمد", style: TextStyle(fontSize: 11))),
                      DropdownMenuItem(value: "rejected", child: Text("مرفوض", style: TextStyle(fontSize: 11))),
                    ],
                    onChanged: (val) => setState(() => _selectedStatus = val ?? "all"),
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (filteredClients.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  children: [
                    Icon(Icons.search_off, size: 48, color: Colors.white24),
                    SizedBox(height: 8),
                    Text("لا توجد نتائج مطابقة", style: TextStyle(color: Colors.white54)),
                  ],
                ),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(Colors.white.withValues(alpha: 0.02)),
                dataRowMinHeight: 56,
                dividerThickness: 0.5,
                columns: const [
                  DataColumn(label: Text("العميل", style: TextStyle(color: Colors.white70, fontSize: 11))),
                  DataColumn(label: Text("الهاتف", style: TextStyle(color: Colors.white70, fontSize: 11))),
                  DataColumn(label: Text("المبلغ", style: TextStyle(color: Colors.white70, fontSize: 11))),
                  DataColumn(label: Text("الحالة", style: TextStyle(color: Colors.white70, fontSize: 11))),
                  DataColumn(label: Text("الآي سكور", style: TextStyle(color: Colors.white70, fontSize: 11))),
                  DataColumn(label: Text("المندوب", style: TextStyle(color: Colors.white70, fontSize: 11))),
                ],
                rows: filteredClients.take(10).map((client) {
                  return DataRow(
                    cells: [
                      DataCell(Text(client.fullName, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12))),
                      DataCell(Text(client.phoneNumber, style: const TextStyle(fontSize: 11, color: Colors.white70))),
                      DataCell(Text(_formatMoney(client.requestedAmount), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white))),
                      DataCell(_buildStatusChip(client.status)),
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _getCreditScoreColor(client.creditScore).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text("${client.creditScore}", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _getCreditScoreColor(client.creditScore))),
                        ),
                      ),
                      DataCell(Text(client.representativeName ?? "-", style: const TextStyle(fontSize: 11, color: Colors.white70))),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  // ========================================================================
  // HELPER METHODS
  // ========================================================================
  Widget _buildStatusChip(String status) {
    Color color;
    String label;
    switch (status) {
      case 'approved': color = const Color(0xFF10B981); label = "معتمد"; break;
      case 'under_review': color = Colors.blueAccent; label = "قيد الدراسة"; break;
      case 'iscore_inquiry': color = Colors.cyan; label = "استعلام"; break;
      case 'preparing_documents': color = Colors.cyan; label = "تحضير"; break;
      case 'at_bank': color = Colors.deepPurpleAccent; label = "في البنك"; break;
      case 'rejected': color = Colors.redAccent; label = "مرفوض"; break;
      default: color = Colors.amber; label = "معلق";
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 10)),
    );
  }

  Color _getCreditScoreColor(int score) {
    if (score >= 700) return const Color(0xFF10B981);
    if (score >= 600) return Colors.amber;
    return Colors.redAccent;
  }

  String _getCreditScoreLabel(int score) {
    if (score >= 700) return "ممتاز 🟢";
    if (score >= 600) return "جيد 🟡";
    return "ضعيف 🔴";
  }

  String _formatMoney(double value) {
    if (value >= 1000000) return "${(value / 1000000).toStringAsFixed(1)}M";
    if (value >= 1000) return "${(value / 1000).toStringAsFixed(0)}K";
    return value.toStringAsFixed(0);
  }

  String _formatMoneyCompact(double value) {
    if (value >= 1000000) return "${(value / 1000000).toStringAsFixed(1)}M";
    if (value >= 1000) return "${(value / 1000).toStringAsFixed(0)}K";
    return value.toStringAsFixed(0);
  }
}

// ========================================================================
// QUICK ACTION MODEL
// ========================================================================
class _QuickActionItem {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  _QuickActionItem(this.label, this.icon, this.color, this.onTap);
}

// ========================================================================
// RING PAINTER
// ========================================================================
class _RingPainter extends CustomPainter {
  final double strokeWidth;
  final double radius;
  final Color bgColor;
  final Color progressColor;
  final double progress;

  _RingPainter({
    required this.strokeWidth,
    required this.radius,
    required this.bgColor,
    required this.progressColor,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    // Background
    final bgPaint = Paint()
      ..color = bgColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, bgPaint);
    // Progress
    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -3.14159 / 2,
      2 * 3.14159 * progress.clamp(0.0, 1.0),
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is _RingPainter && oldDelegate.progress != progress;
  }
}