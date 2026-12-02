import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../core/services/tracking_service.dart';
import '../../models/client_model.dart';
import '../../models/tracking_models.dart';
import '../../providers/client_provider.dart';

class SmartTimelineWidget extends ConsumerStatefulWidget {
  final ClientModel client;
  final Function(String) onViewDocument;
  final Function(InteractionLogModel) onEditFollowUp;
  final Function(String, String, String) onAddFollowUp; // clientId, notes, followUpDate
  final Function(String, String, String) onAddNote; // clientId, actionType, notes

  const SmartTimelineWidget({
    super.key,
    required this.client,
    required this.onViewDocument,
    required this.onEditFollowUp,
    required this.onAddFollowUp,
    required this.onAddNote,
  });

  @override
  ConsumerState<SmartTimelineWidget> createState() => _SmartTimelineWidgetState();
}

class _SmartTimelineWidgetState extends ConsumerState<SmartTimelineWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  final Map<TimelineSection, bool> _expandedSections = {};
  int _selectedFilterIndex = 0; // 0: الكل، 1: يتطلب إجراء، 2: المتابعات، 3: المستندات، 4: الاتصالات

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    // افتراضياً جميع الأقسام مفتوحة
    for (final section in TimelineSection.values) {
      _expandedSections[section] = true;
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeProvider);
    final isModern = themeMode.isModern;
    final timelineGroups = TrackingService.buildClientTimeline(widget.client);
    final alerts = TrackingService.generateAlerts([widget.client]);

    // فلاتر العرض
    final filterOptions = [
      {'label': 'الكل', 'icon': Icons.list, 'sections': null},
      {'label': 'يتطلب إجراء', 'icon': Icons.warning_amber, 'sections': <TimelineSection>[
        TimelineSection.followUps,
        TimelineSection.documents,
      ]},
      {'label': 'المتابعات', 'icon': Icons.schedule, 'sections': <TimelineSection>[
        TimelineSection.followUps,
      ]},
      {'label': 'المستندات', 'icon': Icons.description, 'sections': <TimelineSection>[
        TimelineSection.documents,
      ]},
      {'label': 'التواصل', 'icon': Icons.chat, 'sections': <TimelineSection>[
        TimelineSection.communications,
      ]},
      {'label': 'الحالات', 'icon': Icons.flag, 'sections': <TimelineSection>[
        TimelineSection.statusHistory,
      ]},
      {'label': 'المالية', 'icon': Icons.credit_score, 'sections': <TimelineSection>[
        TimelineSection.financialProducts,
        TimelineSection.distributions,
        TimelineSection.operations,
      ]},
    ];

    // تطبيق الفلتر
    final filteredGroups = _selectedFilterIndex == 0
        ? timelineGroups
        : timelineGroups.where((g) {
            final filterSections = filterOptions[_selectedFilterIndex]['sections'] as List<TimelineSection>?;
            return filterSections?.contains(g.section) ?? false;
          }).toList();

    final totalEvents = timelineGroups.fold(0, (sum, g) => sum + g.events.length);
    final actionRequiredCount = alerts.where((a) => a.severity != AlertSeverity.none).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header with Stats
        _buildHeader(totalEvents, actionRequiredCount, isModern),

        // Filter Chips
        _buildFilterChips(filterOptions, isModern),

        // Alerts Banner
        if (actionRequiredCount > 0)
          _buildAlertsBanner(alerts.where((a) => a.severity != AlertSeverity.none).toList(), isModern),

        // Timeline
        Expanded(
          child: filteredGroups.isEmpty
              ? _buildEmptyState(isModern)
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: filteredGroups.length,
                  itemBuilder: (context, index) {
                    final group = filteredGroups[index];
                    return _buildTimelineSection(group, isModern);
                  },
                ),
        ),

        // Quick Action Bar
        _buildQuickActions(isModern),
      ],
    );
  }

  Widget _buildHeader(int totalEvents, int alertCount, bool isModern) {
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
      child: Row(
        children: [
          Icon(
            Icons.timeline,
            color: isModern ? const Color(0xFF00E5FF) : TfcColors.primary,
            size: 22,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
          'الخط الزمني الذكي',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: isModern ? Colors.white : TfcColors.onSurface,
          ),
                ),
                Text(
                  '$totalEvents حدث • ${widget.client.fullName}',
                  style: TextStyle(
                    fontSize: 11,
                    color: isModern ? Colors.white54 : TfcColors.outline,
                  ),
                ),
              ],
            ),
          ),
          if (alertCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.warning_amber, color: Colors.red, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    '$alertCount إجراء مطلوب',
                    style: const TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(width: 8),
          // Expand/Collapse All
          IconButton(
            onPressed: () {
              setState(() {
                final allExpanded = _expandedSections.values.every((v) => v);
                for (final key in _expandedSections.keys) {
                  _expandedSections[key] = !allExpanded;
                }
              });
            },
            icon: Icon(
              _expandedSections.values.every((v) => v)
                  ? Icons.expand_less
                  : Icons.expand_more,
              color: isModern ? Colors.white54 : TfcColors.outline,
              size: 20,
            ),
            tooltip: 'طي/فتح الكل',
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips(List<Map> filters, bool isModern) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        itemBuilder: (context, index) {
          final filter = filters[index];
          final isSelected = _selectedFilterIndex == index;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilterChip(
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    filter['icon'] as IconData,
                    size: 14,
                    color: isSelected
                        ? (isModern ? Colors.black : Colors.white)
                        : (isModern ? Colors.white70 : TfcColors.outline),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    filter['label'] as String,
                    style: TextStyle(fontSize: 11),
                  ),
                ],
              ),
              selected: isSelected,
              onSelected: (selected) {
                if (selected) {
                  setState(() => _selectedFilterIndex = index);
                }
              },
              backgroundColor: isModern ? const Color(0xFF1E293B) : TfcColors.surfaceDim,
              selectedColor: isModern ? const Color(0xFF00E5FF) : TfcColors.primary,
              labelStyle: TextStyle(
                color: isSelected
                    ? (isModern ? Colors.black : Colors.white)
                    : (isModern ? Colors.white70 : TfcColors.outline),
              ),
              checkmarkColor: isModern ? Colors.black : Colors.white,
              side: BorderSide(
                color: isSelected
                    ? (isModern ? Colors.transparent : TfcColors.primary)
                    : (isModern ? Colors.white10 : TfcColors.outline.withValues(alpha: 0.3)),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAlertsBanner(List<SmartAlert> alerts, bool isModern) {
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber, color: Colors.red, size: 18),
              const SizedBox(width: 8),
              Text(
                'تنبيهات تتطلب إجراء',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...alerts.map((alert) => _buildAlertItem(alert, isModern)).toList(),
        ],
      ),
    );
  }

  Widget _buildAlertItem(SmartAlert alert, bool isModern) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isModern ? const Color(0xFF0F172A) : TfcColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: alert.color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: alert.color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(alert.icon, color: alert.color, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert.title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: isModern ? Colors.white : TfcColors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  alert.message,
                  style: TextStyle(
                    fontSize: 10,
                    color: isModern ? Colors.white70 : TfcColors.outline,
                  ),
                ),
              ],
            ),
          ),
          if (alert.actionLabel != null && alert.onAction != null)
            TextButton(
              onPressed: alert.onAction,
              style: TextButton.styleFrom(
                foregroundColor: alert.color,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                alert.actionLabel!,
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTimelineSection(TimelineSectionGroup group, bool isModern) {
    final isExpanded = _expandedSections[group.section] ?? true;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isModern ? const Color(0xFF1E293B) : TfcColors.surfaceDim,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: group.color.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        children: [
          // Section Header
          InkWell(
            onTap: () {
              setState(() {
                _expandedSections[group.section] = !isExpanded;
              });
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: group.color.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(group.icon, color: group.color, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          group.arabicTitle,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: isModern ? Colors.white : TfcColors.onSurface,
                          ),
                        ),
                        Text(
                          '${group.events.length} حدث${group.actionRequiredCount > 0 ? ' • ${group.actionRequiredCount} يتطلب إجراء' : ''}',
                          style: TextStyle(
                            fontSize: 10,
                            color: group.actionRequiredCount > 0
                                ? Colors.orange
                                : (isModern ? Colors.white54 : TfcColors.outline),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: isModern ? Colors.white54 : TfcColors.outline,
                  ),
                ],
              ),
            ),
          ),

          // Events List
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: _buildEventsList(group, isModern),
            crossFadeState: isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 200),
          ),
        ],
      ),
    );
  }

  Widget _buildEventsList(TimelineSectionGroup group, bool isModern) {
    return Container(
      decoration: BoxDecoration(
        color: isModern ? const Color(0xFF0F172A) : TfcColors.surface,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
      ),
      child: Column(
        children: group.events.asMap().entries.map((entry) {
          final index = entry.key;
          final event = entry.value;
          final isLast = index == group.events.length - 1;

          return _buildTimelineEvent(event, group.color, isLast, isModern);
        }).toList(),
      ),
    );
  }

  Widget _buildTimelineEvent(
    ClientTimelineEvent event,
    Color sectionColor,
    bool isLast,
    bool isModern,
  ) {
    final timeAgo = _getTimeAgo(event.timestamp);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline Line
          Column(
            children: [
              // Top connector
              if (index > 0)
                Container(
                  width: 2,
                  height: 20,
                  color: sectionColor.withValues(alpha: 0.3),
                ),
              // Event Dot
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: event.color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isModern ? const Color(0xFF0F172A) : TfcColors.surface,
                    width: 3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: event.color.withValues(alpha: 0.4),
                      blurRadius: 4,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
              // Bottom connector
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: sectionColor.withValues(alpha: 0.3),
                  ),
                ),
            ],
          ),

          const SizedBox(width: 12),

          // Event Content
          Expanded(
            child: Container(
              padding: const EdgeInsets.only(top: 4, bottom: 12, right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Event Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: event.color.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          event.arabicType,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: event.color,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          event.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: isModern ? Colors.white : TfcColors.onSurface,
                          ),
                        ),
                      ),
                      Text(
                        timeAgo,
                        style: TextStyle(
                          fontSize: 10,
                          color: isModern ? Colors.white38 : TfcColors.outline,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 4),

                  // Description
                  if (event.description.isNotEmpty)
                    Text(
                      event.description,
                      style: TextStyle(
                        fontSize: 11,
                        color: isModern ? Colors.white70 : TfcColors.outline,
                        height: 1.4,
                      ),
                    ),

                  // Metadata
                  if (event.metadata.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _buildMetadataRow(event, isModern),
                  ],

                  // Action Required
                  if (event.hasActionRequired && event.actionLabel != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.flag, color: Colors.orange, size: 12),
                              const SizedBox(width: 4),
                              Text(
                                'يتطلب إجراء: ${event.actionLabel}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.orange,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (event.onAction != null) ...[
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: event.onAction,
                            style: TextButton.styleFrom(
                              foregroundColor: event.color,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              event.actionLabel!,
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],

                  // Performed By
                  if (event.performedBy != null && event.performedBy!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.person_outline,
                          size: 11,
                          color: isModern ? Colors.white38 : TfcColors.outline,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'بواسطة: ${event.performedBy}',
                          style: TextStyle(
                            fontSize: 10,
                            color: isModern ? Colors.white38 : TfcColors.outline,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetadataRow(ClientTimelineEvent event, bool isModern) {
    final metadataWidgets = <Widget>[];

    if (event.metadata['followUpDate'] != null) {
      final date = DateTime.tryParse(event.metadata['followUpDate']);
      if (date != null) {
        metadataWidgets.add(_buildMetaChip(
          'مواعيد: ${date.day}/${date.month}/${date.year}',
          Icons.schedule,
          Colors.amber,
          isModern,
        ));
      }
    }

    if (event.metadata['documentName'] != null) {
      metadataWidgets.add(_buildMetaChip(
        event.metadata['documentName'],
        Icons.description,
        Colors.blue,
        isModern,
      ));
    }

    if (event.metadata['bankName'] != null) {
      metadataWidgets.add(_buildMetaChip(
        event.metadata['bankName'],
        Icons.account_balance,
        Colors.teal,
        isModern,
      ));
    }

    if (event.metadata['installment'] != null) {
      metadataWidgets.add(_buildMetaChip(
        'قسط: ${event.metadata['installment']}',
        Icons.attach_money,
        Colors.green,
        isModern,
      ));
    }

    if (event.metadata['value'] != null) {
      metadataWidgets.add(_buildMetaChip(
        'قيمة: ${event.metadata['value']}',
        Icons.monetization_on,
        Colors.purple,
        isModern,
      ));
    }

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: metadataWidgets,
    );
  }

  Widget _buildMetaChip(String label, IconData icon, Color color, bool isModern) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isModern) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.timeline_outlined,
            size: 64,
            color: isModern ? Colors.white24 : TfcColors.outline.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          Text(
            'لا توجد أحداث في هذا القسم',
            style: TextStyle(
              fontSize: 14,
              color: isModern ? Colors.white54 : TfcColors.outline,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'سيظهر هنا سجل أنشطة العميل',
            style: TextStyle(
              fontSize: 12,
              color: isModern ? Colors.white38 : TfcColors.outline.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions(bool isModern) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isModern ? const Color(0xFF1E293B) : TfcColors.surfaceDim,
        border: Border(
          top: BorderSide(
            color: isModern ? Colors.white10 : TfcColors.outline.withValues(alpha: 0.2),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildQuickActionButton(
              'إضافة متابعة',
              Icons.schedule,
              Colors.amber,
              () => _showAddFollowUpDialog(),
              isModern,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildQuickActionButton(
              'إضافة ملاحظة',
              Icons.note_add,
              Colors.blue,
              () => _showAddNoteDialog(),
              isModern,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildQuickActionButton(
              'تغيير الحالة',
              Icons.flag,
              Colors.purple,
              () => _showChangeStatusDialog(),
              isModern,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionButton(
    String label,
    IconData icon,
    Color color,
    VoidCallback onTap,
    bool isModern,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddFollowUpDialog() {
    final notesController = TextEditingController();
    DateTime? selectedDate = DateTime.now().add(const Duration(days: 1));

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: ref.watch(themeProvider).isModern ? const Color(0xFF1E293B) : TfcColors.surfaceDim,
          title: const Text('إضافة متابعة', textAlign: TextAlign.right),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: notesController,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات المتابعة',
                  hintText: 'مثال: طلب كشف حساب بنكي لآخر 3 أشهر',
                ),
                maxLines: 3,
                textAlign: TextAlign.right,
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.calendar_today),
                title: Text('تاريخ المتابعة: ${selectedDate!.day}/${selectedDate.month}/${selectedDate.year}'),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate!,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) {
                    setDialogState(() => selectedDate = picked);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () {
                if (notesController.text.trim().isNotEmpty) {
                  widget.onAddFollowUp(
                    widget.client.id,
                    notesController.text.trim(),
                    selectedDate!.toIso8601String(),
                  );
                  Navigator.pop(context);
                }
              },
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddNoteDialog() {
    final notesController = TextEditingController();
    String selectedActionType = 'ملاحظة عامة';

    final actionTypes = [
      'ملاحظة عامة',
      'مكالمة هاتفية',
      'اجتماع حضوري',
      'مراسلة بريدية',
      'طلب مستندات',
      'متابعة بنكية',
      'أخرى',
    ];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: ref.watch(themeProvider).isModern ? const Color(0xFF1E293B) : TfcColors.surfaceDim,
          title: const Text('إضافة ملاحظة', textAlign: TextAlign.right),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: selectedActionType,
                decoration: const InputDecoration(labelText: 'نوع الإجراء'),
                items: actionTypes.map((type) => DropdownMenuItem(
                  value: type,
                  child: Text(type, textAlign: TextAlign.right),
                )).toList(),
                onChanged: (value) => setDialogState(() => selectedActionType = value!),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesController,
                decoration: const InputDecoration(
                  labelText: 'الملاحظات',
                  hintText: 'اكتب ملاحظاتك هنا...',
                ),
                maxLines: 4,
                textAlign: TextAlign.right,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () {
                if (notesController.text.trim().isNotEmpty) {
                  widget.onAddNote(
                    widget.client.id,
                    selectedActionType,
                    notesController.text.trim(),
                  );
                  Navigator.pop(context);
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangeStatusDialog() {
    final currentStatus = widget.client.status;
    final columns = KanbanColumn.defaultColumns;
    final validNextStatuses = columns
        .where((c) => c.order > columns.firstWhere((col) => col.status == currentStatus).order)
        .map((c) => c.status)
        .toList();

    if (validNextStatuses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('العميل في حالة نهائية لا يمكن تغييرها')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: ref.watch(themeProvider).isModern ? const Color(0xFF1E293B) : TfcColors.surfaceDim,
        title: const Text('تغيير الحالة', textAlign: TextAlign.right),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: validNextStatuses.map((status) {
            final col = KanbanColumn.getByStatus(status)!;
            return ListTile(
              leading: Icon(col.icon, color: col.color),
              title: Text(col.title, textAlign: TextAlign.right, style: TextStyle(color: col.color)),
              subtitle: Text('المهلة: ${col.slaDays} يوم', textAlign: TextAlign.right),
              onTap: () {
                Navigator.pop(context);
                ref.read(clientProvider.notifier).updateClientStatus(
                  widget.client.id,
                  status,
                  ref.read(ref.watch(authProvider).notifier).fullName,
                );
              },
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
        ],
      ),
    );
  }

  String _getTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 0) {
      if (difference.inDays == 1) return 'أمس';
      if (difference.inDays < 7) return 'منذ ${difference.inDays} أيام';
      if (difference.inDays < 30) return 'منذ ${(difference.inDays / 7).floor()} أسبوع';
      if (difference.inDays < 365) return 'منذ ${(difference.inDays / 30).floor()} شهر';
      return 'منذ ${(difference.inDays / 365).floor()} سنة';
    } else if (difference.inHours > 0) {
      return 'منذ ${difference.inHours} ساعة';
    } else if (difference.inMinutes > 0) {
      return 'منذ ${difference.inMinutes} دقيقة';
    } else {
      return 'الآن';
    }
  }
}

// Extension to get index in list
extension ListIndexExtension<T> on List<T> {
  int indexOfElement(T element) {
    for (int i = 0; i < length; i++) {
      if (this[i] == element) return i;
    }
    return -1;
  }
}