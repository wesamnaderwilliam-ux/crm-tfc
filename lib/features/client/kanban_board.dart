import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:collection/collection.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../../core/theme.dart';
import '../../core/services/tracking_service.dart';
import '../../core/utils/client_visibility_helper.dart';
import '../../models/client_model.dart';
import '../../models/tracking_models.dart';
import '../../providers/client_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/employees_provider.dart';
import '../../providers/theme_provider.dart';
import '../dashboard/dashboard_screen.dart';
import 'client_details_screen.dart';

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
  String _searchQuery = '';
  Set<String> _selectedStatuses = {};
  Set<String> _selectedReps = {};
  int? _minCreditScore;
  int? _maxCreditScore;
  double? _minAmount;
  double? _maxAmount;
  bool _showOverdueOnly = false;
  bool _showPendingDocsOnly = false;
  bool _filtersExpanded = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final clientState = ref.watch(clientProvider);
    final employeesState = ref.watch(employeesProvider);

    if (clientState.isLoading) {
      return Skeletonizer(
        enabled: true,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(12),
          itemCount: 4,
          itemBuilder: (_, __) => Container(
            width: 280,
            margin: const EdgeInsets.all(8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: TfcColors.surfaceDim,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(
                3,
                (_) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(10),
                  ),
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
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          // Header with Stats & Alerts
          _buildHeader(stats, unreadAlerts.length, isModern),

          // Search & Filter Bar
          _buildFilterBar(allReps, isModern),

          // Kanban Board
          Expanded(
            child: _buildKanbanBoard(groupedCards, filteredCards, isModern),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(KanbanStats stats, int alertCount, bool isModern) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isModern ? const Color(0xFF0F172A) : TfcColors.surfaceDim,
        border: Border(
          bottom: BorderSide(
            color: isModern ? Colors.white10 : TfcColors.outline.withValues(alpha: 0.2),
          ),
        ),
      ),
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
                        Icon(
                          Icons.view_kanban,
                          color: isModern ? const Color(0xFF00E5FF) : TfcColors.primary,
                          size: 24,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'لوحة كانبان - تتبع الطلبات',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isModern ? Colors.white : TfcColors.onSurface,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${stats.totalCards} طلب • ${_formatMoney(stats.totalAmount)} ج.م إجمالي',
                      style: TextStyle(
                        fontSize: 12,
                        color: isModern ? Colors.white60 : TfcColors.outline,
                      ),
                    ),
                  ],
                ),
              ),
              // Alert Badge
              if (alertCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.warning_amber, color: Colors.red, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        '$alertCount تنبيه',
                        style: const TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(width: 12),
              // Quick Stats
              Row(
                children: [
                  _buildStatChip(
                    'متأخر',
                    stats.totalOverdue.toString(),
                    Colors.red,
                    Icons.timer_off,
                  ),
                  const SizedBox(width: 8),
                  _buildStatChip(
                    'قريب',
                    stats.totalDueSoon.toString(),
                    Colors.orange,
                    Icons.schedule,
                  ),
                  const SizedBox(width: 8),
                  _buildStatChip(
                    'مستندات',
                    stats.pendingDocuments.toString(),
                    Colors.blue,
                    Icons.description,
                  ),
                ],
              ),
            ],
          ),

          // Column Summary Chips
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: KanbanColumn.defaultColumns.map((col) {
                final colStats = stats.columnStats.firstWhereOrNull((s) => s.column.status == col.status);
                final count = colStats?.count ?? 0;
                final overdue = colStats?.overdueCount ?? 0;
                final dueSoon = colStats?.dueSoonCount ?? 0;

                return Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: col.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: col.color.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(col.icon, color: col.color, size: 14),
                      const SizedBox(width: 6),
                      Text(
                        col.title,
                        style: TextStyle(
                          color: col.color,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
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
                            color: Colors.red,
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
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip(String label, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isModern ? const Color(0xFF1E293B) : TfcColors.surfaceDim,
        border: Border(
          bottom: BorderSide(
            color: isModern ? Colors.white10 : TfcColors.outline.withValues(alpha: 0.2),
          ),
        ),
      ),
      child: Column(
        children: [
          // Search Row
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'بحث بالاسم، الرقم القومي، المندوب، المحافظة...',
                    hintStyle: TextStyle(
                      color: isModern ? Colors.white38 : TfcColors.outline,
                      fontSize: 12,
                    ),
                    prefixIcon: Icon(
                      Icons.search,
                      color: isModern ? Colors.white38 : TfcColors.outline,
                      size: 18,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: Icon(
                              Icons.clear,
                              color: isModern ? Colors.white38 : TfcColors.outline,
                              size: 18,
                            ),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: isModern ? const Color(0xFF0F172A) : TfcColors.surfaceDim,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: isModern ? Colors.white10 : TfcColors.outline.withValues(alpha: 0.3),
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  style: TextStyle(color: isModern ? Colors.white : TfcColors.onSurface),
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
              ),
              const SizedBox(width: 8),
              // Filter Toggle
              IconButton(
                onPressed: () => setState(() => _filtersExpanded = !_filtersExpanded),
                icon: Icon(
                  _filtersExpanded ? Icons.filter_alt_off : Icons.filter_alt,
                  color: _hasActiveFilters ? (isModern ? const Color(0xFF00E5FF) : TfcColors.primary) : (isModern ? Colors.white38 : TfcColors.outline),
                ),
                tooltip: 'الفلاتر',
              ),
            ],
          ),

          // Expanded Filters
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: _buildExpandedFilters(allReps, isModern),
            crossFadeState: _filtersExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 200),
          ),

          // Active Filter Chips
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
        // Status Filter
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            const SizedBox(
              width: 80,
              child: Text('الحالة:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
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
              backgroundColor: col.color.withValues(alpha: 0.1),
              selectedColor: col.color.withValues(alpha: 0.3),
              checkmarkColor: col.color,
              side: BorderSide(color: col.color.withValues(alpha: 0.5)),
              labelStyle: TextStyle(color: col.color),
            )),
          ],
        ),
        const SizedBox(height: 8),
        // Representative Filter
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            const SizedBox(
              width: 80,
              child: Text('المندوب:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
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
            )),
          ],
        ),
        const SizedBox(height: 8),
        // Numeric Filters
        Row(
          children: [
            Expanded(
              child: _buildNumberFilter(
                'آي سكور من',
                _minCreditScore?.toString() ?? '',
                (v) => setState(() => _minCreditScore = int.tryParse(v)),
                isModern,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildNumberFilter(
                'آي سكور إلى',
                _maxCreditScore?.toString() ?? '',
                (v) => setState(() => _maxCreditScore = int.tryParse(v)),
                isModern,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildNumberFilter(
                'المبلغ من (K)',
                _minAmount?.toString() ?? '',
                (v) => setState(() => _minAmount = double.tryParse(v)),
                isModern,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildNumberFilter(
                'المبلغ إلى (K)',
                _maxAmount?.toString() ?? '',
                (v) => setState(() => _maxAmount = double.tryParse(v)),
                isModern,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Boolean Filters
        Row(
          children: [
            FilterChip(
              label: const Text('متابعات متأخرة فقط', style: TextStyle(fontSize: 10)),
              selected: _showOverdueOnly,
              onSelected: (v) => setState(() => _showOverdueOnly = v),
              backgroundColor: Colors.red.withValues(alpha: 0.1),
              selectedColor: Colors.red.withValues(alpha: 0.3),
            ),
            const SizedBox(width: 8),
            FilterChip(
              label: const Text('مستندات معلقة فقط', style: TextStyle(fontSize: 10)),
              selected: _showPendingDocsOnly,
              onSelected: (v) => setState(() => _showPendingDocsOnly = v),
              backgroundColor: Colors.blue.withValues(alpha: 0.1),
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

  Widget _buildNumberFilter(String label, String value, Function(String) onChanged, bool isModern) {
    return TextField(
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontSize: 10, color: isModern ? Colors.white54 : TfcColors.outline),
        filled: true,
        fillColor: isModern ? const Color(0xFF0F172A) : TfcColors.surfaceDim,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: isModern ? Colors.white10 : TfcColors.outline.withValues(alpha: 0.3)),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        isDense: true,
      ),
      style: TextStyle(fontSize: 11, color: isModern ? Colors.white : TfcColors.onSurface),
      keyboardType: TextInputType.number,
      onChanged: onChanged,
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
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
    bool isModern,
  ) {
    final allStats = TrackingService.getKanbanStats(allFilteredCards).columnStats;
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 650;
        final isTablet = constraints.maxWidth >= 650 && constraints.maxWidth < 1100;
        final double colWidth = isMobile
            ? (constraints.maxWidth * 0.84).clamp(260.0, 340.0)
            : (isTablet ? 290.0 : 310.0);

        return Scrollbar(
          thumbVisibility: !isMobile,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            itemCount: KanbanColumn.defaultColumns.length,
            itemBuilder: (context, index) {
              final column = KanbanColumn.defaultColumns[index];
              final cards = groupedCards[column.status] ?? [];
              final colStats = allStats.firstWhereOrNull((s) => s.column.status == column.status);
              return SizedBox(
                width: colWidth,
                child: _buildKanbanColumn(column, cards, colStats, isModern),
              );
            },
          ),
        );
      },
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
      decoration: BoxDecoration(
        color: isModern ? const Color(0xFF1E293B) : TfcColors.surfaceDim,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: overdueCount > 0
              ? Colors.red.withValues(alpha: 0.5)
              : dueSoonCount > 0
                  ? Colors.orange.withValues(alpha: 0.5)
                  : column.color.withValues(alpha: 0.3),
          width: overdueCount > 0 || dueSoonCount > 0 ? 2 : 1,
        ),
      ),
      child: Column(
        children: [
          // Column Header
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: column.color.withValues(alpha: 0.15),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              border: Border(
                bottom: BorderSide(
                  color: column.color.withValues(alpha: 0.3),
                ),
              ),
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
                          fontSize: 13,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: column.color,
                        borderRadius: BorderRadius.circular(10),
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
                        _buildColumnBadge('⚠$overdueCount متأخر', Colors.red),
                      if (dueSoonCount > 0) ...[
                        if (overdueCount > 0) const SizedBox(width: 4),
                        _buildColumnBadge('⏳$dueSoonCount قريب', Colors.orange),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Cards List
          Expanded(
            child: cards.isEmpty
                ? _buildEmptyColumn(column, isModern)
                : DragTarget<KanbanCard>(
                    onWillAccept: (card) => true,
                    onAccept: (card) => _moveCardToColumn(card, column.status),
                    builder: (context, candidateData, rejectedData) {
                      final isDragOver = candidateData.isNotEmpty;
                      return ListView.builder(
                        padding: const EdgeInsets.all(8),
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

          // Column Footer Stats
          if (stats != null && stats.totalAmount > 0)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.02),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
                border: Border(
                  top: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'إجمالي: ${_formatMoney(stats.totalAmount)} ج.م',
                    style: TextStyle(
                      color: isModern ? Colors.white70 : TfcColors.outline,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'معدل: ${stats.avgDaysInStatus.toStringAsFixed(1)} يوم',
                    style: TextStyle(
                      color: isModern ? Colors.white54 : TfcColors.outline,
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
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildEmptyColumn(KanbanColumn column, bool isModern) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            column.icon,
            color: column.color.withValues(alpha: 0.3),
            size: 48,
          ),
          const SizedBox(height: 12),
          Text(
            'لا توجد طلبات',
            style: TextStyle(
              color: isModern ? Colors.white38 : TfcColors.outline,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'اسحب بطاقة إلى هنا',
            style: TextStyle(
              color: isModern ? Colors.white24 : TfcColors.outline.withValues(alpha: 0.5),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKanbanCard(
    KanbanCard card,
    KanbanColumn column,
    bool isModern,
    bool isDragOver,
  ) {
    final slaStatus = column.getSlaStatus(card.daysInCurrentStatus);
    final isOverdue = column.isOverdue(card.daysInCurrentStatus);
    final isDueSoon = column.isDueSoon(card.daysInCurrentStatus);

    return Draggable<KanbanCard>(
      data: card,
      feedback: Material(
        color: Colors.transparent,
        child: _buildCardContent(card, column, isModern, true),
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
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isModern ? const Color(0xFF0F172A) : TfcColors.surfaceDim,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isOverdue
              ? Colors.red.withValues(alpha: 0.5)
              : isDueSoon
                  ? Colors.orange.withValues(alpha: 0.5)
                  : isModern ? Colors.white10 : TfcColors.outline.withValues(alpha: 0.2),
          width: isOverdue || isDueSoon ? 2 : 1,
        ),
        boxShadow: isDragging
            ? [
                BoxShadow(
                  color: column.color.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: InkWell(
        onTap: () => widget.onViewClient(card.clientId),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: Name + Credit Score
              Row(
                children: [
                  Expanded(
                    child: Text(
                      card.clientName,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: isModern ? Colors.white : TfcColors.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _buildCreditScoreBadge(card.creditScore, isModern),
                ],
              ),
              const SizedBox(height: 6),

              // Amount
              Row(
                children: [
                  Icon(
                    Icons.attach_money,
                    size: 13,
                    color: isModern ? const Color(0xFF10B981) : TfcColors.success,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _formatMoney(card.requestedAmount),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: isModern ? const Color(0xFF10B981) : TfcColors.success,
                    ),
                  ),
                  const Spacer(),
                  if (card.governorate != null && card.governorate!.isNotEmpty)
                    Text(
                      card.governorate!,
                      style: TextStyle(
                        fontSize: 10,
                        color: isModern ? Colors.white38 : TfcColors.outline,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),

              // Rep + Days in Status
              Row(
                children: [
                  Icon(
                    Icons.person_outline,
                    size: 12,
                    color: isModern ? Colors.white38 : TfcColors.outline,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      card.representativeName,
                      style: TextStyle(
                        fontSize: 10,
                        color: isModern ? Colors.white54 : TfcColors.outline,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: isOverdue
                          ? Colors.red.withValues(alpha: 0.2)
                          : isDueSoon
                              ? Colors.orange.withValues(alpha: 0.2)
                              : column.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${card.daysInCurrentStatus}يوم',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: isOverdue
                            ? Colors.red
                            : isDueSoon
                                ? Colors.orange
                                : column.color,
                      ),
                    ),
                  ),
                ],
              ),

              // Tags Row
              if (card.hasOverdueFollowUp || card.hasPendingDocuments || card.pendingFollowUpsCount > 0) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    if (card.hasOverdueFollowUp)
                      _buildMiniTag('⚠ متابعة متأخرة', Colors.red, isModern),
                    if (card.hasPendingDocuments)
                      _buildMiniTag('📄 مستندات معلقة', Colors.blue, isModern),
                    if (card.pendingFollowUpsCount > 0 && !card.hasOverdueFollowUp)
                      _buildMiniTag('⏳ ${card.pendingFollowUpsCount} متابعة', Colors.amber, isModern),
                  ],
                ),
              ],

              // SLA Status
              if (slaStatus.isNotEmpty) ...[
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isOverdue
                        ? Colors.red.withValues(alpha: 0.15)
                        : isDueSoon
                            ? Colors.orange.withValues(alpha: 0.15)
                            : column.color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isOverdue
                          ? Colors.red.withValues(alpha: 0.4)
                          : isDueSoon
                              ? Colors.orange.withValues(alpha: 0.4)
                              : column.color.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isOverdue ? Icons.timer_off : isDueSoon ? Icons.schedule : Icons.check_circle,
                        size: 10,
                        color: isOverdue ? Colors.red : isDueSoon ? Colors.orange : column.color,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          slaStatus,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: isOverdue ? Colors.red : isDueSoon ? Colors.orange : column.color,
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

  Widget _buildCreditScoreBadge(int score, bool isModern) {
    Color color;
    if (score >= 700) color = Colors.green;
    else if (score >= 600) color = Colors.amber;
    else if (score >= 500) color = Colors.orange;
    else color = Colors.red;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        score.toString(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _buildMiniTag(String text, Color color, bool isModern) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 8,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  void _moveCardToColumn(KanbanCard card, String newStatus) {
    // Update client status via provider
    ref.read(clientProvider.notifier).updateClientStatus(
      card.clientId,
      newStatus,
      ref.read(authProvider).fullName,
    );

    // Show feedback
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