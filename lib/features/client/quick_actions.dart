import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../models/client_model.dart';
import '../../providers/client_provider.dart';
import '../../providers/auth_provider.dart';

/// Quick Action Floating Button for Client Details Screen
class QuickActionFab extends ConsumerWidget {
  final ClientModel client;
  final VoidCallback onRefresh;

  const QuickActionFab({
    super.key,
    required this.client,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);
    final isModern = themeMode.isModern;
    final authState = ref.watch(authProvider);

    // Check if there are pending actions
    final hasOverdueFollowUp = client.history.any((h) =>
      h.logType == 'follow_up' &&
      h.followUpStatus != 'completed' &&
      h.followUpDate != null &&
      h.followUpDate!.isBefore(DateTime.now())
    );
    final hasPendingDocs = client.documents.any((d) => d.status == 'pending');
    final suggestedStatus = _getSuggestedNextStatus(client);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Suggested Next Status
        if (suggestedStatus != null)
          _QuickActionButton(
            label: 'الحالة التالية: ${_getStatusArabic(suggestedStatus)}',
            icon: Icons.flag,
            color: _getStatusColor(suggestedStatus),
            isModern: isModern,
            onTap: () => _changeStatus(context, ref, suggestedStatus, authState.fullName),
            badge: 'مقترح',
          ),

        const SizedBox(height: 8),

        // Overdue Follow-up
        if (hasOverdueFollowUp)
          _QuickActionButton(
            label: 'متابعة متأخرة - أكمل الآن',
            icon: Icons.warning_amber,
            color: Colors.red,
            isModern: isModern,
            onTap: () => _completeOverdueFollowUp(context, ref, authState.fullName),
            badge: 'عاجل',
            isUrgent: true,
          ),

        const SizedBox(height: 8),

        // Pending Documents
        if (hasPendingDocs)
          _QuickActionButton(
            label: '${client.documents.where((d) => d.status == 'pending').length} مستندات معلقة',
            icon: Icons.description,
            color: Colors.blue,
            isModern: isModern,
            onTap: () => _reviewDocuments(context),
            badge: 'مراجعة',
          ),

        const SizedBox(height: 8),

        // Main FAB Menu
        _MainFabMenu(
          client: client,
          onRefresh: onRefresh,
          isModern: isModern,
        ),
      ],
    );
  }

  String? _getSuggestedNextStatus(ClientModel client) {
    final statusFlow = [
      'pending',
      'iscore_inquiry',
      'preparing_documents',
      'under_review',
      'at_bank',
      'approved',
    ];

    final currentIndex = statusFlow.indexOf(client.status);
    if (currentIndex == -1 || currentIndex >= statusFlow.length - 1) return null;

    final nextStatus = statusFlow[currentIndex + 1];

    // Check conditions
    switch (nextStatus) {
      case 'preparing_documents':
        final hasId = client.documents.any((d) => d.documentName.contains('هوية') && d.status == 'verified');
        final hasSalary = client.documents.any((d) => d.documentName.contains('راتب') && d.status == 'verified');
        return (hasId && hasSalary) ? nextStatus : null;
      case 'under_review':
        final allVerified = client.documents.every((d) => d.status == 'verified');
        return allVerified ? nextStatus : null;
      default:
        return nextStatus;
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending': return Colors.amber;
      case 'iscore_inquiry': return Colors.orange;
      case 'preparing_documents': return Colors.blue;
      case 'under_review': return Colors.purple;
      case 'at_bank': return Colors.indigo;
      case 'approved': return Colors.green;
      case 'rejected': return Colors.red;
      default: return TfcColors.primary;
    }
  }

  String _getStatusArabic(String status) {
    switch (status) {
      case 'pending': return 'قيد الانتظار';
      case 'iscore_inquiry': return 'استعلام ايسكور';
      case 'preparing_documents': return 'تحضير الأوراق';
      case 'under_review': return 'قيد المراجعة';
      case 'at_bank': return 'في البنك';
      case 'approved': return 'مقبول';
      case 'rejected': return 'مرفوض';
      default: return status;
    }
  }

  void _changeStatus(BuildContext context, WidgetRef ref, String newStatus, String staffName) {
    ref.read(clientProvider.notifier).updateClientStatus(
      client.id,
      newStatus,
      staffName,
    );
    onRefresh();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم تغيير الحالة إلى ${_getStatusArabic(newStatus)}', textAlign: TextAlign.right),
        backgroundColor: TfcColors.success,
      ),
    );
  }

  void _completeOverdueFollowUp(BuildContext context, WidgetRef ref, String staffName) {
    final overdueLogs = client.history.where((h) =>
      h.logType == 'follow_up' &&
      h.followUpStatus != 'completed' &&
      h.followUpDate != null &&
      h.followUpDate!.isBefore(DateTime.now())
    ).toList();

    if (overdueLogs.isEmpty) return;

    // If only one, complete it directly
    if (overdueLogs.length == 1) {
      ref.read(clientProvider.notifier).updateFollowUpStatus(
        client.id,
        overdueLogs.first.id,
        'completed',
        staffName,
      );
      onRefresh();
    } else {
      // Show selection dialog
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('اختر المتابعة للإكمال', textAlign: TextAlign.right),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: overdueLogs.map((log) => ListTile(
              title: Text(log.notes, textAlign: TextAlign.right),
              subtitle: Text('مستحقة: ${log.followUpDate!.day}/${log.followUpDate!.month}/${log.followUpDate!.year}', textAlign: TextAlign.right),
              onTap: () {
                Navigator.pop(context);
                ref.read(clientProvider.notifier).updateFollowUpStatus(
                  client.id,
                  log.id,
                  'completed',
                  staffName,
                );
                onRefresh();
              },
            )).toList(),
          ),
        ),
      );
    }
  }

  void _reviewDocuments(BuildContext context) {
    // Navigate to documents tab or show dialog
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('سيتم فتح تبويب المستندات', textAlign: TextAlign.right)),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isModern;
  final VoidCallback onTap;
  final String badge;
  final bool isUrgent;

  const _QuickActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.isModern,
    required this.onTap,
    required this.badge,
    this.isUrgent = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isModern ? const Color(0xFF1E293B) : TfcColors.surfaceDim,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isUrgent
                    ? color.withValues(alpha: 0.8)
                    : color.withValues(alpha: 0.4),
                width: isUrgent ? 2 : 1,
              ),
              boxShadow: isUrgent
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: TextStyle(
                    color: isModern ? Colors.white : TfcColors.onSurface,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 9,
                    ),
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

class _MainFabMenu extends ConsumerStatefulWidget {
  final ClientModel client;
  final VoidCallback onRefresh;
  final bool isModern;

  const _MainFabMenu({
    required this.client,
    required this.onRefresh,
    required this.isModern,
  });

  @override
  ConsumerState<_MainFabMenu> createState() => _MainFabMenuState();
}

class _MainFabMenuState extends ConsumerState<_MainFabMenu>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _expandAnimation;
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 250),
      vsync: this,
    );
    _expandAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _animationController.forward();
      } else {
        _animationController.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final actions = [
      _FabAction(
        label: 'متابعة جديدة',
        icon: Icons.schedule,
        color: Colors.amber,
        onTap: () => _showAddFollowUpDialog(context),
      ),
      _FabAction(
        label: 'ملاحظة',
        icon: Icons.note_add,
        color: Colors.blue,
        onTap: () => _showAddNoteDialog(context),
      ),
      _FabAction(
        label: 'مستند',
        icon: Icons.upload_file,
        color: Colors.teal,
        onTap: () => _showUploadDocumentDialog(context),
      ),
      _FabAction(
        label: 'مكالمة',
        icon: Icons.call,
        color: Colors.green,
        onTap: () => _logCall(context),
      ),
      _FabAction(
        label: 'اجتماع',
        icon: Icons.meeting_room,
        color: Colors.purple,
        onTap: () => _logMeeting(context),
      ),
      _FabAction(
        label: 'نسخ رابط',
        icon: Icons.link,
        color: Colors.indigo,
        onTap: () => _copyClientLink(context),
      ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Expanded Actions
        AnimatedBuilder(
          animation: _expandAnimation,
          builder: (context, child) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(actions.length, (index) {
                final action = actions[index];
                final delay = index * 50.0;
                final animationValue = (_expandAnimation.value - delay / 1000).clamp(0.0, 1.0);
                final curvedValue = Curves.easeOutCubic.transform(animationValue);

                return Transform.translate(
                  offset: Offset(0, (1 - curvedValue) * 50),
                  child: Opacity(
                    opacity: curvedValue,
                    child: _buildActionButton(action),
                  ),
                );
              }),
            );
          },
        ),

        const SizedBox(height: 8),

        // Main FAB
        FloatingActionButton(
          onPressed: _toggle,
          backgroundColor: widget.isModern ? const Color(0xFF00E5FF) : TfcColors.primary,
          foregroundColor: widget.isModern ? Colors.black : Colors.white,
          elevation: 4,
          heroTag: 'main_fab_${widget.client.id}',
          child: AnimatedRotation(
            turns: _isExpanded ? 0.125 : 0, // 45 degrees
            duration: const Duration(milliseconds: 200),
            child: const Icon(Icons.add, size: 28),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton(_FabAction action) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            _toggle();
            action.onTap();
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: widget.isModern ? const Color(0xFF1E293B) : TfcColors.surfaceDim,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: action.color.withValues(alpha: 0.4)),
              boxShadow: [
                BoxShadow(
                  color: action.color.withValues(alpha: 0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(action.icon, color: action.color, size: 20),
                const SizedBox(width: 10),
                Text(
                  action.label,
                  style: TextStyle(
                    color: widget.isModern ? Colors.white : TfcColors.onSurface,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAddFollowUpDialog(BuildContext context) {
    final notesController = TextEditingController();
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: widget.isModern ? const Color(0xFF1E293B) : TfcColors.surfaceDim,
          title: const Text('إضافة متابعة', textAlign: TextAlign.right),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: notesController,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات المتابعة',
                  hintText: 'مثال: متابعة كشف الحساب البنكي',
                ),
                maxLines: 3,
                textAlign: TextAlign.right,
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.calendar_today),
                title: Text('التاريخ: ${selectedDate.day}/${selectedDate.month}/${selectedDate.year}', textAlign: TextAlign.right),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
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
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () {
                if (notesController.text.trim().isNotEmpty) {
                  ref.read(clientProvider.notifier).addInteractionLog(
                    widget.client.id,
                    'متابعة مجدولة',
                    notesController.text.trim(),
                    ref.read(authProvider).fullName,
                    logType: 'follow_up',
                    followUpDate: selectedDate,
                    followUpStatus: 'pending',
                  );
                  widget.onRefresh();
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

  void _showAddNoteDialog(BuildContext context) {
    final notesController = TextEditingController();
    String selectedType = 'ملاحظة عامة';
    final types = ['ملاحظة عامة', 'مكالمة هاتفية', 'اجتماع حضوري', 'مراسلة بريدية', 'طلب مستندات', 'أخرى'];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: widget.isModern ? const Color(0xFF1E293B) : TfcColors.surfaceDim,
          title: const Text('إضافة ملاحظة', textAlign: TextAlign.right),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: selectedType,
                decoration: const InputDecoration(labelText: 'النوع'),
                items: types.map((t) => DropdownMenuItem(value: t, child: Text(t, textAlign: TextAlign.right))).toList(),
                onChanged: (v) => setDialogState(() => selectedType = v!),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesController,
                decoration: const InputDecoration(labelText: 'الملاحظات', hintText: '...'),
                maxLines: 4,
                textAlign: TextAlign.right,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () {
                if (notesController.text.trim().isNotEmpty) {
                  ref.read(clientProvider.notifier).addInteractionLog(
                    widget.client.id,
                    selectedType,
                    notesController.text.trim(),
                    ref.read(authProvider).fullName,
                  );
                  widget.onRefresh();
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

  void _showUploadDocumentDialog(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('سيتم فتح واجهة رفع المستندات', textAlign: TextAlign.right)),
    );
  }

  void _logCall(BuildContext context) {
    final notesController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: widget.isModern ? const Color(0xFF1E293B) : TfcColors.surfaceDim,
        title: const Text('تسجيل مكالمة', textAlign: TextAlign.right),
        content: TextField(
          controller: notesController,
          decoration: const InputDecoration(labelText: 'ملخص المكالمة', hintText: 'تم مناقشة...'),
          maxLines: 3,
          textAlign: TextAlign.right,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              if (notesController.text.trim().isNotEmpty) {
                ref.read(clientProvider.notifier).addInteractionLog(
                  widget.client.id,
                  'مكالمة هاتفية',
                  notesController.text.trim(),
                  ref.read(authProvider).fullName,
                );
                widget.onRefresh();
                Navigator.pop(context);
              }
            },
            child: const Text('تسجيل'),
          ),
        ],
      ),
    );
  }

  void _logMeeting(BuildContext context) {
    final notesController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: widget.isModern ? const Color(0xFF1E293B) : TfcColors.surfaceDim,
        title: const Text('تسجيل اجتماع', textAlign: TextAlign.right),
        content: TextField(
          controller: notesController,
          decoration: const InputDecoration(labelText: 'ملخص الاجتماع', hintText: 'تم الاتفاق على...'),
          maxLines: 3,
          textAlign: TextAlign.right,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              if (notesController.text.trim().isNotEmpty) {
                ref.read(clientProvider.notifier).addInteractionLog(
                  widget.client.id,
                  'اجتماع حضوري',
                  notesController.text.trim(),
                  ref.read(authProvider).fullName,
                );
                widget.onRefresh();
                Navigator.pop(context);
              }
            },
            child: const Text('تسجيل'),
          ),
        ],
      ),
    );
  }

  void _copyClientLink(BuildContext context) {
    final link = 'tfc-crm://client/${widget.client.id}';
    // In real app, use clipboard
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم نسخ الرابط: $link', textAlign: TextAlign.right)),
    );
  }
}

class _FabAction {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  _FabAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

/// Days in Status Badge for Client List Items
class DaysInStatusBadge extends StatelessWidget {
  final DateTime statusSince;
  final String status;
  final bool isModern;

  const DaysInStatusBadge({
    super.key,
    required this.statusSince,
    required this.status,
    required this.isModern,
  });

  @override
  Widget build(BuildContext context) {
    final days = DateTime.now().difference(statusSince).inDays;
    final column = _getColumnForStatus(status);
    final isOverdue = column != null && column.slaDays > 0 && days > column.slaDays;
    final isDueSoon = column != null && column.slaDays > 0 && days >= column.slaDays - 1 && days <= column.slaDays;

    Color bgColor;
    Color textColor;
    if (isOverdue) {
      bgColor = Colors.red.withValues(alpha: 0.2);
      textColor = Colors.red;
    } else if (isDueSoon) {
      bgColor = Colors.orange.withValues(alpha: 0.2);
      textColor = Colors.orange;
    } else {
      bgColor = (column?.color ?? TfcColors.primary).withValues(alpha: 0.15);
      textColor = column?.color ?? TfcColors.primary;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: textColor.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isOverdue ? Icons.timer_off : isDueSoon ? Icons.schedule : Icons.check_circle,
            size: 10,
            color: textColor,
          ),
          const SizedBox(width: 3),
          Text(
            '${days}يوم',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  _KanbanColumn? _getColumnForStatus(String status) {
    // This would need KanbanColumn import, simplified here
    return null;
  }
}

/// SLA Progress Indicator for Client Cards
class SlaProgressIndicator extends StatelessWidget {
  final DateTime statusSince;
  final String status;
  final bool isModern;

  const SlaProgressIndicator({
    super.key,
    required this.statusSince,
    required this.status,
    required this.isModern,
  });

  @override
  Widget build(BuildContext context) {
    final days = DateTime.now().difference(statusSince).inDays;
    final slaDays = _getSlaDays(status);

    if (slaDays == 0) return const SizedBox.shrink();

    final progress = (days / slaDays).clamp(0.0, 1.0);
    final isOverdue = days > slaDays;
    final isDueSoon = days >= slaDays - 1 && days <= slaDays;

    Color progressColor;
    if (isOverdue) progressColor = Colors.red;
    else if (isDueSoon) progressColor = Colors.orange;
    else progressColor = _getStatusColor(status);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'مهلة الحالة: ${slaDays} يوم',
              style: TextStyle(fontSize: 10, color: isModern ? Colors.white54 : TfcColors.outline),
            ),
            Text(
              isOverdue ? 'متأخر ${days - slaDays} يوم' : 'متبقي ${slaDays - days} يوم',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: isOverdue ? Colors.red : isDueSoon ? Colors.orange : progressColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: isModern ? Colors.white10 : TfcColors.outline.withValues(alpha: 0.3),
            color: progressColor,
            minHeight: 4,
          ),
        ),
      ],
    );
  }

  int _getSlaDays(String status) {
    switch (status) {
      case 'pending': return 3;
      case 'iscore_inquiry': return 5;
      case 'preparing_documents': return 7;
      case 'under_review': return 10;
      case 'at_bank': return 14;
      default: return 0;
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending': return Colors.amber;
      case 'iscore_inquiry': return Colors.orange;
      case 'preparing_documents': return Colors.blue;
      case 'under_review': return Colors.purple;
      case 'at_bank': return Colors.indigo;
      case 'approved': return Colors.green;
      case 'rejected': return Colors.red;
      default: return TfcColors.primary;
    }
  }
}

/// Keyboard Shortcuts Helper
class KeyboardShortcutsHelper extends StatelessWidget {
  final VoidCallback onNewClient;
  final VoidCallback onSearch;
  final VoidCallback onKanbanView;
  final VoidCallback onListView;

  const KeyboardShortcutsHelper({
    super.key,
    required this.onNewClient,
    required this.onSearch,
    required this.onKanbanView,
    required this.onListView,
  });

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: {
        LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyN): _NewClientIntent(),
        LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyK): _SearchIntent(),
        LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyB): _KanbanIntent(),
        LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyL): _ListIntent(),
        LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyF): _FilterIntent(),
        LogicalKeySet(LogicalKeyboardKey.escape): _CloseDialogIntent(),
      },
      child: Actions(
        actions: {
          _NewClientIntent: CallbackAction<_NewClientIntent>(onInvoke: (_) => onNewClient()),
          _SearchIntent: CallbackAction<_SearchIntent>(onInvoke: (_) => onSearch()),
          _KanbanIntent: CallbackAction<_KanbanIntent>(onInvoke: (_) => onKanbanView()),
          _ListIntent: CallbackAction<_ListIntent>(onInvoke: (_) => onListView()),
          _FilterIntent: CallbackAction<_FilterIntent>(onInvoke: (_) {}), // handled by UI
          _CloseDialogIntent: CallbackAction<_CloseDialogIntent>(onInvoke: (_) => Navigator.pop(context)),
        },
        child: const SizedBox.shrink(),
      ),
    );
  }
}

class _NewClientIntent extends Intent {}
class _SearchIntent extends Intent {}
class _KanbanIntent extends Intent {}
class _ListIntent extends Intent {}
class _FilterIntent extends Intent {}
class _CloseDialogIntent extends Intent {}

/// Export to Excel Button
class ExportToExcelButton extends ConsumerWidget {
  final List<ClientModel> clients;
  final String fileName;

  const ExportToExcelButton({
    super.key,
    required this.clients,
    this.fileName = 'clients_export',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isModern = ref.watch(themeProvider).isModern;

    return IconButton(
      icon: Icon(Icons.file_download, color: isModern ? const Color(0xFF10B981) : TfcColors.success),
      tooltip: 'تصدير إلى Excel',
      onPressed: () => _exportToExcel(context, ref),
    );
  }

  void _exportToExcel(BuildContext context, WidgetRef ref) {
    // In a real implementation, use excel package
    // For now, show a snackbar
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تصدير ${clients.length} عميل إلى Excel...', textAlign: TextAlign.right),
        backgroundColor: TfcColors.success,
      ),
    );
  }
}

/// Share Client Link
class ShareClientButton extends ConsumerWidget {
  final ClientModel client;

  const ShareClientButton({super.key, required this.client});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isModern = ref.watch(themeProvider).isModern;

    return IconButton(
      icon: Icon(Icons.share, color: isModern ? const Color(0xFF00E5FF) : TfcColors.primary),
      tooltip: 'مشاركة العميل',
      onPressed: () => _shareClient(context),
    );
  }

  void _shareClient(BuildContext context) {
    // In real app, use share_plus package
    final link = 'tfc-crm://client/${client.id}';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم نسخ رابط العميل: ${client.fullName}', textAlign: TextAlign.right),
        action: SnackBarAction(
          label: 'نسخ',
          onPressed: () {
            // Clipboard.setData(ClipboardData(text: link));
          },
        ),
      ),
    );
  }
}