import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:collection/collection.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../../core/theme.dart';
import '../../core/services/tracking_service.dart';
import '../../core/utils/client_visibility_helper.dart';
import '../../models/tracking_models.dart';
import '../../providers/client_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/employees_provider.dart';
import '../../providers/theme_provider.dart';

// =============================================================================
// DARK NEUMORPHISM HELPERS (Scoped to Kanban Board)
// =============================================================================

class _NeuColors {
  static const Color base = Color(0xFF131B2E);
  static const Color surface = Color(0xFF172138);
  static const Color surfacePressed = Color(0xFF0E1525);
  static const Color lightShadow = Color(0xFF233252);
  static const Color darkShadow = Color(0xFF060A13);
}

BoxDecoration _neuRaisedDecoration({
  Color color = _NeuColors.surface,
  double radius = 18,
  Color? borderColor,
  double borderWidth = 1,
  double elevation = 1.0,
}) {
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: borderColor ?? Colors.white.withValues(alpha: 0.05),
      width: borderWidth,
    ),
    boxShadow: [
      BoxShadow(
        color: _NeuColors.darkShadow.withValues(alpha: 0.82),
        offset: Offset(5 * elevation, 5 * elevation),
        blurRadius: 12 * elevation,
        spreadRadius: 0.5,
      ),
      BoxShadow(
        color: _NeuColors.lightShadow.withValues(alpha: 0.55),
        offset: Offset(-4 * elevation, -4 * elevation),
        blurRadius: 10 * elevation,
        spreadRadius: 0,
      ),
    ],
  );
}

BoxDecoration _neuPressedDecoration({
  Color color = _NeuColors.surfacePressed,
  double radius = 14,
  Color? borderColor,
}) {
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: borderColor ?? Colors.black.withValues(alpha: 0.35),
      width: 1,
    ),
    boxShadow: [
      BoxShadow(
        color: _NeuColors.darkShadow.withValues(alpha: 0.7),
        offset: const Offset(2, 2),
        blurRadius: 5,
      ),
      BoxShadow(
        color: _NeuColors.lightShadow.withValues(alpha: 0.22),
        offset: const Offset(-2, -2),
        blurRadius: 4,
      ),
    ],
  );
}

class _SwipeScrollBehavior extends MaterialScrollBehavior {
  const _SwipeScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

class KanbanBoardScreen extends ConsumerStatefulWidget {
  final Function(String) onViewClient;
  final Function(String)? onEditClient;

  const KanbanBoardScreen({
    super.key,
    required this.onViewClient,
    this.onEditClient,
  });

  @override
  ConsumerState<KanbanBoardScreen> createState() => _KanbanBoardScreenState();
}

class _KanbanBoardScreenState extends ConsumerState<KanbanBoardScreen> {
  final TextEditingController _searchController = TextEditingController();
  late final PageController _pageController;
  final ScrollController _desktopScrollController = ScrollController();

  int _currentSectionIndex = 0;
  String _searchQuery = '';
  final Set<String> _selectedStatuses = {};
  final Set<String> _selectedReps = {};
  int? _minCreditScore;
  int? _maxCreditScore;
  double? _minAmount;
  double? _maxAmount;
  bool _showOverdueOnly = false;
  bool _showPendingDocsOnly = false;
  bool _filtersExpanded = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.90);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _pageController.dispose();
    _desktopScrollController.dispose();
    super.dispose();
  }

  void _jumpToSection(int index, {required bool isSwipeLayout, required double desktopColWidth}) {
    setState(() => _currentSectionIndex = index);
    if (isSwipeLayout) {
      if (_pageController.hasClients) {
        _pageController.animateToPage(
          index,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
    } else if (_desktopScrollController.hasClients) {
      final target = (index * desktopColWidth).clamp(
        0.0,
        _desktopScrollController.position.maxScrollExtent,
      );
      _desktopScrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final clientState = ref.watch(clientProvider);
    final employeesState = ref.watch(employeesProvider);

    if (clientState.isLoading) {
      return Skeletonizer(
        enabled: true,
        child: Container(
          color: _NeuColors.base,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(14),
            itemCount: 4,
            itemBuilder: (_, __) => Container(
              width: 280,
              margin: const EdgeInsets.all(8),
              padding: const EdgeInsets.all(14),
              decoration: _neuRaisedDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List.generate(
                  3,
                  (_) => Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: _neuPressedDecoration(),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("اسم العميل التجريبي"),
                        SizedBox(height: 6),
                        Text("500,000 ج.م"),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // فلترة العملاء حسب الصلاحيات (الموظف: عملاؤه فقط، المدير: عملاؤه وعملاء موظفيه، الأدمن: الكل)
    final visibleClients = ClientVisibilityHelper.filterClients(
      clients: clientState.clients,
      authState: authState,
      allEmployees: employeesState.employees,
    );

    final kanbanCards = TrackingService.clientsToKanbanCards(visibleClients);
    final filteredCards = TrackingService.searchKanbanCards(
      kanbanCards,
      query: _searchQuery.isNotEmpty ? _searchQuery : null,
      statuses: _selectedStatuses.isNotEmpty ? _selectedStatuses.toList() : null,
      representatives: _selectedReps.isNotEmpty ? _selectedReps.toList() : null,
      minCreditScore: _minCreditScore,
      maxCreditScore: _maxCreditScore,
      minAmount: _minAmount,
      maxAmount: _maxAmount,
      hasOverdueFollowUp: _showOverdueOnly ? true : null,
      hasPendingDocuments: _showPendingDocsOnly ? true : null,
    );

    final groupedCards = TrackingService.groupCardsByStatus(filteredCards);
    final stats = TrackingService.getKanbanStats(kanbanCards);
    final alerts = TrackingService.generateAlerts(visibleClients);
    final unreadAlerts = alerts.where((a) => !a.isRead).toList();

    final allReps = visibleClients
        .map((c) => c.representativeName ?? 'غير محدد')
        .toSet()
        .toList()
      ..sort();

    final themeMode = ref.watch(themeProvider);
    final isModern = themeMode.isModern;

    return Scaffold(
      backgroundColor: _NeuColors.base,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isSwipeLayout = constraints.maxWidth < 900;
          const double desktopColWidth = 316.0;

          return Column(
            children: [
              // Header with Neumorphism Stats & Quick Section Jump Chips
              _buildHeader(
                stats,
                unreadAlerts.length,
                isModern,
                isSwipeLayout: isSwipeLayout,
                desktopColWidth: desktopColWidth,
              ),

              // Search & Filter Bar (Neumorphism)
              _buildFilterBar(allReps, isModern),

              // Kanban Board (Swipeable PageView on Mobile/Tablet + Mouse/Touch Draggable on Desktop)
              Expanded(
                child: _buildKanbanBoard(
                  groupedCards,
                  filteredCards,
                  isModern,
                  isSwipeLayout: isSwipeLayout,
                  desktopColWidth: desktopColWidth,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(
    KanbanStats stats,
    int alertCount,
    bool isModern, {
    required bool isSwipeLayout,
    required double desktopColWidth,
  }) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      padding: const EdgeInsets.all(14),
      decoration: _neuRaisedDecoration(radius: 20, elevation: 0.9),
      child: Column(
        children: [
          // Top Row: Title + Alerts + Total Stats
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: _neuPressedDecoration(radius: 12),
                          child: Icon(
                            Icons.view_kanban_rounded,
                            color: isModern ? const Color(0xFF00E5FF) : TfcColors.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Flexible(
                          child: Text(
                            'لوحة كانبان - تتبع الطلبات',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${stats.totalCards} طلب • ${_formatMoney(stats.totalAmount)} ج.م إجمالي • اسحب للتنقل بين الأقسام',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.white60,
                      ),
                    ),
                  ],
                ),
              ),

              // Alert Badge
              if (alertCount > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: _neuRaisedDecoration(
                    color: const Color(0xFF231624),
                    radius: 16,
                    borderColor: Colors.red.withValues(alpha: 0.45),
                    elevation: 0.6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 15),
                      const SizedBox(width: 5),
                      Text(
                        '$alertCount تنبيه',
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
              ],

              // Quick Stats (Neumorphic pills)
              if (!isSwipeLayout)
                Row(
                  children: [
                    _buildStatChip('متأخر', stats.totalOverdue.toString(), Colors.redAccent, Icons.timer_off),
                    const SizedBox(width: 8),
                    _buildStatChip('قريب', stats.totalDueSoon.toString(), Colors.orangeAccent, Icons.schedule),
                    const SizedBox(width: 8),
                    _buildStatChip('مستندات', stats.pendingDocuments.toString(), Colors.lightBlueAccent, Icons.description),
                  ],
                ),
            ],
          ),

          // Section Navigation Chips (Clickable to jump + highlights active swiped section)
          const SizedBox(height: 12),
          ScrollConfiguration(
            behavior: const _SwipeScrollBehavior(),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: List.generate(KanbanColumn.defaultColumns.length, (index) {
                  final col = KanbanColumn.defaultColumns[index];
                  final colStats = stats.columnStats.firstWhereOrNull((s) => s.column.status == col.status);
                  final count = colStats?.count ?? 0;
                  final overdue = colStats?.overdueCount ?? 0;
                  final isActive = _currentSectionIndex == index;

                  return GestureDetector(
                    onTap: () => _jumpToSection(
                      index,
                      isSwipeLayout: isSwipeLayout,
                      desktopColWidth: desktopColWidth,
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.only(right: 10, top: 2, bottom: 2),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: isActive
                          ? _neuPressedDecoration(
                              color: col.color.withValues(alpha: 0.16),
                              radius: 16,
                              borderColor: col.color.withValues(alpha: 0.65),
                            )
                          : _neuRaisedDecoration(
                              color: _NeuColors.surface,
                              radius: 16,
                              borderColor: col.color.withValues(alpha: 0.25),
                              elevation: 0.55,
                            ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(col.icon, color: col.color, size: 14),
                          const SizedBox(width: 6),
                          Text(
                            col.title,
                            style: TextStyle(
                              color: isActive ? Colors.white : col.color,
                              fontWeight: FontWeight.bold,
                              fontSize: 11.5,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: col.color,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              count.toString(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          if (overdue > 0) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: Colors.redAccent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '⚠$overdue',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 9,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip(String label, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: _neuRaisedDecoration(
        color: _NeuColors.surface,
        radius: 12,
        borderColor: color.withValues(alpha: 0.35),
        elevation: 0.55,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 4),
          Text(
            '$label: $value',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(List<String> allReps, bool isModern) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.all(10),
      decoration: _neuRaisedDecoration(radius: 16, elevation: 0.65),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  decoration: _neuPressedDecoration(radius: 12),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'بحث بالاسم، الرقم القومي، المندوب، المحافظة...',
                      hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                      prefixIcon: const Icon(Icons.search, color: TfcColors.primary, size: 18),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, color: Colors.white54, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: () => setState(() => _filtersExpanded = !_filtersExpanded),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.all(10),
                  decoration: _filtersExpanded || _hasActiveFilters
                      ? _neuPressedDecoration(
                          color: TfcColors.primary.withValues(alpha: 0.16),
                          radius: 12,
                          borderColor: TfcColors.primary.withValues(alpha: 0.5),
                        )
                      : _neuRaisedDecoration(radius: 12, elevation: 0.55),
                  child: Icon(
                    _filtersExpanded ? Icons.filter_alt_off_rounded : Icons.filter_alt_rounded,
                    color: _hasActiveFilters || _filtersExpanded ? TfcColors.primary : Colors.white60,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),

          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: _buildExpandedFilters(allReps, isModern),
            crossFadeState: _filtersExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 220),
          ),

          if (_hasActiveFilters) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _buildActiveFilterChips(isModern),
            ),
          ],
        ],
      ),
    );
  }

  bool get _hasActiveFilters =>
      _selectedStatuses.isNotEmpty ||
      _selectedReps.isNotEmpty ||
      _minCreditScore != null ||
      _maxCreditScore != null ||
      _minAmount != null ||
      _maxAmount != null ||
      _showOverdueOnly ||
      _showPendingDocsOnly;

  Widget _buildExpandedFilters(List<String> allReps, bool isModern) {
    return Column(
      children: [
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            const SizedBox(
              width: 80,
              child: Text('الحالة:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white70)),
            ),
            ...KanbanColumn.defaultColumns.map((col) => FilterChip(
              label: Text(col.title, style: const TextStyle(fontSize: 10)),
              selected: _selectedStatuses.contains(col.status),
              onSelected: (selected) {
                setState(() {
                  if (selected) {
                    _selectedStatuses.add(col.status);
                  } else {
                    _selectedStatuses.remove(col.status);
                  }
                });
              },
              backgroundColor: _NeuColors.surfacePressed,
              selectedColor: col.color.withValues(alpha: 0.25),
              checkmarkColor: col.color,
              side: BorderSide(color: col.color.withValues(alpha: 0.45)),
              labelStyle: TextStyle(color: col.color),
            )),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            const SizedBox(
              width: 80,
              child: Text('المندوب:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white70)),
            ),
            ...allReps.map((rep) => FilterChip(
              label: Text(rep, style: const TextStyle(fontSize: 10)),
              selected: _selectedReps.contains(rep),
              onSelected: (selected) {
                setState(() {
                  if (selected) {
                    _selectedReps.add(rep);
                  } else {
                    _selectedReps.remove(rep);
                  }
                });
              },
              backgroundColor: _NeuColors.surfacePressed,
              selectedColor: TfcColors.primary.withValues(alpha: 0.25),
            )),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildNumberFilter(
                'آي سكور من',
                _minCreditScore?.toString() ?? '',
                (v) => setState(() => _minCreditScore = int.tryParse(v)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildNumberFilter(
                'آي سكور إلى',
                _maxCreditScore?.toString() ?? '',
                (v) => setState(() => _maxCreditScore = int.tryParse(v)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildNumberFilter(
                'المبلغ من (K)',
                _minAmount?.toString() ?? '',
                (v) => setState(() => _minAmount = double.tryParse(v)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildNumberFilter(
                'المبلغ إلى (K)',
                _maxAmount?.toString() ?? '',
                (v) => setState(() => _maxAmount = double.tryParse(v)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            FilterChip(
              label: const Text('متابعات متأخرة فقط', style: TextStyle(fontSize: 10)),
              selected: _showOverdueOnly,
              onSelected: (v) => setState(() => _showOverdueOnly = v),
              backgroundColor: _NeuColors.surfacePressed,
              selectedColor: Colors.red.withValues(alpha: 0.3),
            ),
            const SizedBox(width: 8),
            FilterChip(
              label: const Text('مستندات معلقة فقط', style: TextStyle(fontSize: 10)),
              selected: _showPendingDocsOnly,
              onSelected: (v) => setState(() => _showPendingDocsOnly = v),
              backgroundColor: _NeuColors.surfacePressed,
              selectedColor: Colors.blue.withValues(alpha: 0.3),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: _clearAllFilters,
              icon: const Icon(Icons.clear_all, size: 14),
              label: const Text('مسح الكل', style: TextStyle(fontSize: 11)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildNumberFilter(String label, String value, Function(String) onChanged) {
    return Container(
      decoration: _neuPressedDecoration(radius: 10),
      child: TextField(
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(fontSize: 10, color: Colors.white54),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          isDense: true,
        ),
        style: const TextStyle(fontSize: 11, color: Colors.white),
        keyboardType: TextInputType.number,
        onChanged: onChanged,
      ),
    );
  }

  List<Widget> _buildActiveFilterChips(bool isModern) {
    final chips = <Widget>[];

    for (final status in _selectedStatuses) {
      final col = KanbanColumn.getByStatus(status);
      if (col != null) {
        chips.add(_buildRemovableChip(col.title, col.color, () => setState(() => _selectedStatuses.remove(status))));
      }
    }

    for (final rep in _selectedReps) {
      chips.add(_buildRemovableChip('مندوب: $rep', TfcColors.primary, () => setState(() => _selectedReps.remove(rep))));
    }

    if (_minCreditScore != null) {
      chips.add(_buildRemovableChip('سكور ≥ $_minCreditScore', Colors.teal, () => setState(() => _minCreditScore = null)));
    }
    if (_maxCreditScore != null) {
      chips.add(_buildRemovableChip('سكور ≤ $_maxCreditScore', Colors.teal, () => setState(() => _maxCreditScore = null)));
    }
    if (_minAmount != null) {
      chips.add(_buildRemovableChip('مبلغ ≥ ${_minAmount}K', Colors.amber, () => setState(() => _minAmount = null)));
    }
    if (_maxAmount != null) {
      chips.add(_buildRemovableChip('مبلغ ≤ ${_maxAmount}K', Colors.amber, () => setState(() => _maxAmount = null)));
    }
    if (_showOverdueOnly) {
      chips.add(_buildRemovableChip('متأخر فقط', Colors.red, () => setState(() => _showOverdueOnly = false)));
    }
    if (_showPendingDocsOnly) {
      chips.add(_buildRemovableChip('مستندات معلقة', Colors.blue, () => setState(() => _showPendingDocsOnly = false)));
    }

    return chips;
  }

  Widget _buildRemovableChip(String label, Color color, VoidCallback onRemove) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: _neuRaisedDecoration(
        color: _NeuColors.surface,
        radius: 12,
        borderColor: color.withValues(alpha: 0.45),
        elevation: 0.45,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onRemove,
            child: Icon(Icons.close, size: 12, color: color),
          ),
        ],
      ),
    );
  }

  void _clearAllFilters() {
    setState(() {
      _selectedStatuses.clear();
      _selectedReps.clear();
      _minCreditScore = null;
      _maxCreditScore = null;
      _minAmount = null;
      _maxAmount = null;
      _showOverdueOnly = false;
      _showPendingDocsOnly = false;
    });
  }

  Widget _buildKanbanBoard(
    Map<String, List<KanbanCard>> groupedCards,
    List<KanbanCard> allFilteredCards,
    bool isModern, {
    required bool isSwipeLayout,
    required double desktopColWidth,
  }) {
    final allStats = TrackingService.getKanbanStats(allFilteredCards).columnStats;

    if (isSwipeLayout) {
      // Swipeable PageView across all Kanban sections (supports touch + mouse drag)
      return ScrollConfiguration(
        behavior: const _SwipeScrollBehavior(),
        child: PageView.builder(
          controller: _pageController,
          physics: const BouncingScrollPhysics(),
          onPageChanged: (index) {
            if (_currentSectionIndex != index) {
              setState(() => _currentSectionIndex = index);
            }
          },
          itemCount: KanbanColumn.defaultColumns.length,
          itemBuilder: (context, index) {
            final column = KanbanColumn.defaultColumns[index];
            final cards = groupedCards[column.status] ?? [];
            final colStats = allStats.firstWhereOrNull((s) => s.column.status == column.status);
            return AnimatedPadding(
              duration: const Duration(milliseconds: 220),
              padding: EdgeInsets.symmetric(
                horizontal: 4,
                vertical: _currentSectionIndex == index ? 2 : 8,
              ),
              child: _buildKanbanColumn(column, cards, colStats, isModern),
            );
          },
        ),
      );
    }

    // Desktop: Horizontal Scrollbar + Touch/Mouse Drag Swiping between all sections
    return ScrollConfiguration(
      behavior: const _SwipeScrollBehavior(),
      child: Scrollbar(
        controller: _desktopScrollController,
        thumbVisibility: true,
        child: ListView.builder(
          controller: _desktopScrollController,
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          itemCount: KanbanColumn.defaultColumns.length,
          itemBuilder: (context, index) {
            final column = KanbanColumn.defaultColumns[index];
            final cards = groupedCards[column.status] ?? [];
            final colStats = allStats.firstWhereOrNull((s) => s.column.status == column.status);
            return SizedBox(
              width: desktopColWidth,
              child: _buildKanbanColumn(column, cards, colStats, isModern),
            );
          },
        ),
      ),
    );
  }

  Widget _buildKanbanColumn(
    KanbanColumn column,
    List<KanbanCard> cards,
    KanbanColumnStats? stats,
    bool isModern,
  ) {
    final overdueCount = stats?.overdueCount ?? 0;
    final dueSoonCount = stats?.dueSoonCount ?? 0;

    return Container(
      margin: const EdgeInsets.all(8),
      decoration: _neuRaisedDecoration(
        color: _NeuColors.surface,
        radius: 22,
        borderColor: overdueCount > 0
            ? Colors.redAccent.withValues(alpha: 0.45)
            : dueSoonCount > 0
                ? Colors.orangeAccent.withValues(alpha: 0.45)
                : column.color.withValues(alpha: 0.25),
        borderWidth: overdueCount > 0 || dueSoonCount > 0 ? 1.5 : 1,
        elevation: 1.0,
      ),
      child: Column(
        children: [
          // Neumorphic Column Header
          Container(
            margin: const EdgeInsets.fromLTRB(10, 10, 10, 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: _neuPressedDecoration(
              color: column.color.withValues(alpha: 0.12),
              radius: 16,
              borderColor: column.color.withValues(alpha: 0.3),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(column.icon, color: column.color, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        column.title,
                        style: TextStyle(
                          color: column.color,
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: column.color,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: column.color.withValues(alpha: 0.4),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        cards.length.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                if (overdueCount > 0 || dueSoonCount > 0) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (overdueCount > 0)
                        _buildColumnBadge('⚠$overdueCount متأخر', Colors.redAccent),
                      if (dueSoonCount > 0) ...[
                        if (overdueCount > 0) const SizedBox(width: 4),
                        _buildColumnBadge('⏳$dueSoonCount قريب', Colors.orangeAccent),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Cards List (DragTarget)
          Expanded(
            child: DragTarget<KanbanCard>(
              onWillAcceptWithDetails: (details) => true,
              onAcceptWithDetails: (details) => _moveCardToColumn(details.data, column.status),
              builder: (context, candidateData, rejectedData) {
                final isDragOver = candidateData.isNotEmpty;
                if (cards.isEmpty) {
                  return Container(
                    margin: const EdgeInsets.all(10),
                    decoration: isDragOver
                        ? _neuPressedDecoration(
                            color: column.color.withValues(alpha: 0.10),
                            radius: 16,
                            borderColor: column.color.withValues(alpha: 0.5),
                          )
                        : null,
                    child: _buildEmptyColumn(column, isModern),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  physics: const BouncingScrollPhysics(),
                  itemCount: cards.length,
                  itemBuilder: (context, index) {
                    final card = cards[index];
                    return _buildKanbanCard(card, column, isModern, isDragOver);
                  },
                );
              },
            ),
          ),

          // Neumorphic Column Footer Stats
          if (stats != null && stats.totalAmount > 0)
            Container(
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: _neuPressedDecoration(radius: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'إجمالي: ${_formatMoney(stats.totalAmount)} ج.م',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'معدل: ${stats.avgDaysInStatus.toStringAsFixed(1)} يوم',
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildColumnBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildEmptyColumn(KanbanColumn column, bool isModern) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: _neuPressedDecoration(radius: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(column.icon, color: column.color.withValues(alpha: 0.35), size: 40),
            const SizedBox(height: 10),
            const Text(
              'لا توجد طلبات',
              style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            const Text(
              'اسحب بطاقة إلى هنا',
              style: TextStyle(color: Colors.white30, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKanbanCard(
    KanbanCard card,
    KanbanColumn column,
    bool isModern,
    bool isDragOver,
  ) {
    return Draggable<KanbanCard>(
      data: card,
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: 280,
          child: _buildCardContent(card, column, isModern, true),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.3,
        child: _buildCardContent(card, column, isModern, false),
      ),
      child: _buildCardContent(card, column, isModern, false),
    );
  }

  Widget _buildCardContent(
    KanbanCard card,
    KanbanColumn column,
    bool isModern,
    bool isDragging,
  ) {
    final isOverdue = column.isOverdue(card.daysInCurrentStatus);
    final isDueSoon = column.isDueSoon(card.daysInCurrentStatus);
    final slaStatus = column.getSlaStatus(card.daysInCurrentStatus);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: _neuRaisedDecoration(
        color: _NeuColors.base,
        radius: 16,
        borderColor: isOverdue
            ? Colors.redAccent.withValues(alpha: 0.55)
            : isDueSoon
                ? Colors.orangeAccent.withValues(alpha: 0.55)
                : isDragging
                    ? column.color.withValues(alpha: 0.65)
                    : Colors.white.withValues(alpha: 0.06),
        borderWidth: isOverdue || isDueSoon || isDragging ? 1.5 : 1,
        elevation: isDragging ? 1.25 : 0.75,
      ),
      child: InkWell(
        onTap: () => widget.onViewClient(card.clientId),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: Name + Credit Score
              Row(
                children: [
                  Expanded(
                    child: Text(
                      card.clientName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                        color: Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  _buildCreditScoreBadge(card.creditScore),
                ],
              ),
              const SizedBox(height: 8),

              // Amount + Governorate
              Row(
                children: [
                  const Icon(Icons.attach_money, size: 14, color: Color(0xFF10B981)),
                  const SizedBox(width: 3),
                  Text(
                    _formatMoney(card.requestedAmount),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      color: Color(0xFF10B981),
                    ),
                  ),
                  const Spacer(),
                  if (card.governorate != null && card.governorate!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: _neuPressedDecoration(radius: 8),
                      child: Text(
                        card.governorate!,
                        style: const TextStyle(fontSize: 10, color: Colors.white60),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),

              // Rep + Days in Status
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 12, color: Colors.white54),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      card.representativeName,
                      style: const TextStyle(fontSize: 10.5, color: Colors.white60),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: isOverdue
                          ? Colors.red.withValues(alpha: 0.2)
                          : isDueSoon
                              ? Colors.orange.withValues(alpha: 0.2)
                              : column.color.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${card.daysInCurrentStatus} يوم',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: isOverdue
                            ? Colors.redAccent
                            : isDueSoon
                                ? Colors.orangeAccent
                                : column.color,
                      ),
                    ),
                  ),
                ],
              ),

              // Tags Row
              if (card.hasOverdueFollowUp || card.hasPendingDocuments || card.pendingFollowUpsCount > 0) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    if (card.hasOverdueFollowUp)
                      _buildMiniTag('⚠ متابعة متأخرة', Colors.redAccent),
                    if (card.hasPendingDocuments)
                      _buildMiniTag('📄 مستندات معلقة', Colors.lightBlueAccent),
                    if (card.pendingFollowUpsCount > 0 && !card.hasOverdueFollowUp)
                      _buildMiniTag('⏳ ${card.pendingFollowUpsCount} متابعة', Colors.amberAccent),
                  ],
                ),
              ],

              // SLA Status
              if (slaStatus.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: _neuPressedDecoration(
                    color: isOverdue
                        ? Colors.red.withValues(alpha: 0.12)
                        : isDueSoon
                            ? Colors.orange.withValues(alpha: 0.12)
                            : column.color.withValues(alpha: 0.08),
                    radius: 8,
                    borderColor: isOverdue
                        ? Colors.red.withValues(alpha: 0.4)
                        : isDueSoon
                            ? Colors.orange.withValues(alpha: 0.4)
                            : column.color.withValues(alpha: 0.3),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isOverdue ? Icons.timer_off : isDueSoon ? Icons.schedule : Icons.check_circle,
                        size: 10,
                        color: isOverdue ? Colors.redAccent : isDueSoon ? Colors.orangeAccent : column.color,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          slaStatus,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: isOverdue ? Colors.redAccent : isDueSoon ? Colors.orangeAccent : column.color,
                          ),
                          overflow: TextOverflow.ellipsis,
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
    );
  }

  Widget _buildCreditScoreBadge(int score) {
    Color color;
    if (score >= 700) {
      color = Colors.greenAccent;
    } else if (score >= 600) {
      color = Colors.amberAccent;
    } else if (score >= 500) {
      color = Colors.orangeAccent;
    } else {
      color = Colors.redAccent;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: _neuPressedDecoration(
        color: color.withValues(alpha: 0.12),
        radius: 8,
        borderColor: color.withValues(alpha: 0.45),
      ),
      child: Text(
        score.toString(),
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }

  Widget _buildMiniTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  void _moveCardToColumn(KanbanCard card, String newStatus) {
    ref.read(clientProvider.notifier).updateClientStatus(
          card.clientId,
          newStatus,
          ref.read(authProvider).fullName,
        );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'تم نقل "${card.clientName}" إلى ${KanbanColumn.getByStatus(newStatus)?.title ?? newStatus}',
          textAlign: TextAlign.right,
        ),
        backgroundColor: TfcColors.success,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _formatMoney(double value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(0)}K';
    }
    return value.toStringAsFixed(0);
  }
}
