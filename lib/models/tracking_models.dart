import 'package:flutter/material.dart';
import 'client_model.dart';
import 'prospect_model.dart';

enum TimelineEventType {
  statusChange,
  documentUpload,
  documentVerified,
  documentRejected,
  callLog,
  meeting,
  followUp,
  followUpCompleted,
  followUpOverdue,
  loanAdded,
  loanUpdated,
  loanRemoved,
  cardAdded,
  cardUpdated,
  cardRemoved,
  distributionCreated,
  distributionAccepted,
  distributionRejected,
  operationCreated,
  operationApproved,
  operationRejected,
  noteAdded,
  prospectConverted,
  custom,
}

enum TimelineSection {
  statusHistory,
  documents,
  communications,
  followUps,
  financialProducts,
  distributions,
  operations,
  notes,
}

class ClientTimelineEvent {
  final String id;
  final String clientId;
  final DateTime timestamp;
  final TimelineEventType type;
  final TimelineSection section;
  final String title;
  final String description;
  final String? performedBy;
  final String? performedById;
  final Map<String, dynamic> metadata;
  final bool hasActionRequired;
  final String? actionLabel;
  final VoidCallback? onAction;

  ClientTimelineEvent({
    required this.id,
    required this.clientId,
    required this.timestamp,
    required this.type,
    required this.section,
    required this.title,
    required this.description,
    this.performedBy,
    this.performedById,
    this.metadata = const {},
    this.hasActionRequired = false,
    this.actionLabel,
    this.onAction,
  });

  factory ClientTimelineEvent.fromInteractionLog(
    InteractionLogModel log, {
    String? clientId,
    String? clientName,
  }) {
    TimelineEventType eventType;
    TimelineEventSection section;
    bool hasAction = false;
    String? actionLabel;

    switch (log.logType) {
      case 'follow_up':
        eventType = log.followUpStatus == 'completed'
            ? TimelineEventType.followUpCompleted
            : (log.followUpDate != null && log.followUpDate!.isBefore(DateTime.now())
                ? TimelineEventType.followUpOverdue
                : TimelineEventType.followUp);
        section = TimelineSection.followUps;
        hasAction = log.followUpStatus != 'completed';
        actionLabel = log.followUpStatus == 'completed' ? null : 'إكمال المتابعة';
        break;
      case 'bank_follow_up':
        eventType = TimelineEventType.followUp;
        section = TimelineSection.followUps;
        hasAction = log.followUpStatus != 'completed';
        actionLabel = 'متابعة بنك';
        break;
      case 'file_interaction':
      default:
        if (log.actionType.contains('مستند') || log.actionType.contains('وثيقة')) {
          eventType = TimelineEventType.documentUpload;
          section = TimelineSection.documents;
        } else if (log.actionType.contains('مكالمة')) {
          eventType = TimelineEventType.callLog;
          section = TimelineSection.communications;
        } else if (log.actionType.contains('اجتماع') || log.actionType.contains('حضوري')) {
          eventType = TimelineEventType.meeting;
          section = TimelineSection.communications;
        } else if (log.actionType.contains('حالة') || log.actionType.contains('status')) {
          eventType = TimelineEventType.statusChange;
          section = TimelineSection.statusHistory;
        } else {
          eventType = TimelineEventType.custom;
          section = TimelineSection.notes;
        }
    }

    return ClientTimelineEvent(
      id: log.id,
      clientId: clientId ?? '',
      timestamp: log.createdAt,
      type: eventType,
      section: section,
      title: log.actionType,
      description: log.notes,
      performedBy: log.createdBy,
      hasActionRequired: hasAction,
      actionLabel: actionLabel,
      metadata: {
        'followUpDate': log.followUpDate?.toIso8601String(),
        'followUpStatus': log.followUpStatus,
        'logType': log.logType,
      },
    );
  }

  factory ClientTimelineEvent.fromClientModel(ClientModel client, String actionType, String description, {
    required String performedBy,
    Map<String, dynamic> metadata = const {},
  }) {
    return ClientTimelineEvent(
      id: 'evt-${DateTime.now().millisecondsSinceEpoch}',
      clientId: client.id,
      timestamp: DateTime.now(),
      type: _mapActionToEventType(actionType),
      section: _mapActionToSection(actionType),
      title: actionType,
      description: description,
      performedBy: performedBy,
      metadata: metadata,
    );
  }

  static TimelineEventType _mapActionToEventType(String action) {
    final lower = action.toLowerCase();
    if (lower.contains('حالة') || lower.contains('status')) return TimelineEventType.statusChange;
    if (lower.contains('مستند') || lower.contains('وثيقة')) return TimelineEventType.documentUpload;
    if (lower.contains('قرض') || lower.contains('loan')) return TimelineEventType.loanAdded;
    if (lower.contains('بطاق') || lower.contains('card')) return TimelineEventType.cardAdded;
    if (lower.contains('توزيع') || lower.contains('distribution')) return TimelineEventType.distributionCreated;
    if (lower.contains('عملية') || lower.contains('operation')) return TimelineEventType.operationCreated;
    if (lower.contains('مكالمة') || lower.contains('call')) return TimelineEventType.callLog;
    if (lower.contains('اجتماع') || lower.contains('meeting')) return TimelineEventType.meeting;
    if (lower.contains('متابعة') || lower.contains('follow')) return TimelineEventType.followUp;
    return TimelineEventType.custom;
  }

  static TimelineSection _mapActionToSection(String action) {
    final lower = action.toLowerCase();
    if (lower.contains('حالة') || lower.contains('status')) return TimelineSection.statusHistory;
    if (lower.contains('مستند') || lower.contains('وثيقة')) return TimelineSection.documents;
    if (lower.contains('قرض') || lower.contains('loan') || lower.contains('بطاق') || lower.contains('card')) return TimelineSection.financialProducts;
    if (lower.contains('توزيع') || lower.contains('distribution')) return TimelineSection.distributions;
    if (lower.contains('عملية') || lower.contains('operation')) return TimelineSection.operations;
    if (lower.contains('مكالمة') || lower.contains('call') || lower.contains('اجتماع') || lower.contains('meeting') || lower.contains('متابعة') || lower.contains('follow')) return TimelineSection.communications;
    return TimelineSection.notes;
  }

  IconData get icon {
    switch (type) {
      case TimelineEventType.statusChange:
        return Icons.flag;
      case TimelineEventType.documentUpload:
      case TimelineEventType.documentVerified:
      case TimelineEventType.documentRejected:
        return Icons.description;
      case TimelineEventType.callLog:
        return Icons.call;
      case TimelineEventType.meeting:
        return Icons.meeting_room;
      case TimelineEventType.followUp:
      case TimelineEventType.followUpCompleted:
      case TimelineEventType.followUpOverdue:
        return Icons.schedule;
      case TimelineEventType.loanAdded:
      case TimelineEventType.loanUpdated:
      case TimelineEventType.loanRemoved:
        return Icons.account_balance;
      case TimelineEventType.cardAdded:
      case TimelineEventType.cardUpdated:
      case TimelineEventType.cardRemoved:
        return Icons.credit_card;
      case TimelineEventType.distributionCreated:
      case TimelineEventType.distributionAccepted:
      case TimelineEventType.distributionRejected:
        return Icons.share;
      case TimelineEventType.operationCreated:
      case TimelineEventType.operationApproved:
      case TimelineEventType.operationRejected:
        return Icons.work;
      case TimelineEventType.noteAdded:
        return Icons.note;
      case TimelineEventType.prospectConverted:
        return Icons.person_add;
      case TimelineEventType.custom:
        return Icons.info;
    }
  }

  Color get color {
    switch (type) {
      case TimelineEventType.statusChange:
        return Colors.blue;
      case TimelineEventType.documentUpload:
        return Colors.orange;
      case TimelineEventType.documentVerified:
        return Colors.green;
      case TimelineEventType.documentRejected:
        return Colors.red;
      case TimelineEventType.callLog:
      case TimelineEventType.meeting:
        return Colors.purple;
      case TimelineEventType.followUp:
        return Colors.amber;
      case TimelineEventType.followUpCompleted:
        return Colors.green;
      case TimelineEventType.followUpOverdue:
        return Colors.red;
      case TimelineEventType.loanAdded:
      case TimelineEventType.cardAdded:
      case TimelineEventType.distributionCreated:
      case TimelineEventType.operationCreated:
        return Colors.teal;
      case TimelineEventType.loanRemoved:
      case TimelineEventType.cardRemoved:
      case TimelineEventType.distributionRejected:
      case TimelineEventType.operationRejected:
        return Colors.red;
      case TimelineEventType.loanUpdated:
      case TimelineEventType.cardUpdated:
      case TimelineEventType.distributionAccepted:
      case TimelineEventType.operationApproved:
        return Colors.green;
      case TimelineEventType.noteAdded:
        return Colors.grey;
      case TimelineEventType.prospectConverted:
        return Colors.indigo;
      case TimelineEventType.custom:
        return Colors.blueGrey;
    }
  }

  String get arabicType {
    switch (type) {
      case TimelineEventType.statusChange:
        return 'تغيير الحالة';
      case TimelineEventType.documentUpload:
        return 'رفع مستند';
      case TimelineEventType.documentVerified:
        return 'تم التحقق من المستند';
      case TimelineEventType.documentRejected:
        return 'رفض المستند';
      case TimelineEventType.callLog:
        return 'مكالمة هاتفية';
      case TimelineEventType.meeting:
        return 'اجتماع';
      case TimelineEventType.followUp:
        return 'متابعة مجدولة';
      case TimelineEventType.followUpCompleted:
        return 'متابعة مكتملة';
      case TimelineEventType.followUpOverdue:
        return 'متابعة متأخرة';
      case TimelineEventType.loanAdded:
        return 'إضافة قرض';
      case TimelineEventType.loanUpdated:
        return 'تحديث قرض';
      case TimelineEventType.loanRemoved:
        return 'حذف قرض';
      case TimelineEventType.cardAdded:
        return 'إضافة بطاقة/طلب';
      case TimelineEventType.cardUpdated:
        return 'تحديث بطاقة/طلب';
      case TimelineEventType.cardRemoved:
        return 'حذف بطاقة/طلب';
      case TimelineEventType.distributionCreated:
        return 'إنشاء توزيع';
      case TimelineEventType.distributionAccepted:
        return 'قبول توزيع';
      case TimelineEventType.distributionRejected:
        return 'رفض توزيع';
      case TimelineEventType.operationCreated:
        return 'إنشاء عملية';
      case TimelineEventType.operationApproved:
        return 'موافقة عملية';
      case TimelineEventType.operationRejected:
        return 'رفض عملية';
      case TimelineEventType.noteAdded:
        return 'ملاحظة';
      case TimelineEventType.prospectConverted:
        return 'تحويل عميل محتمل';
      case TimelineEventType.custom:
        return 'إجراء آخر';
    }
  }
}

class TimelineSectionGroup {
  final TimelineSection section;
  final List<ClientTimelineEvent> events;
  final int actionRequiredCount;

  TimelineSectionGroup({
    required this.section,
    required this.events,
  }) : actionRequiredCount = events.where((e) => e.hasActionRequired).length;

  String get arabicTitle {
    switch (section) {
      case TimelineSection.statusHistory:
        return 'تاريخ الحالات';
      case TimelineSection.documents:
        return 'المستندات';
      case TimelineSection.communications:
        return 'التواصل';
      case TimelineSection.followUps:
        return 'المتابعات';
      case TimelineSection.financialProducts:
        return 'المنتجات المالية';
      case TimelineSection.distributions:
        return 'التوزيعات';
      case TimelineSection.operations:
        return 'العمليات';
      case TimelineSection.notes:
        return 'ملاحظات';
    }
  }

  IconData get icon {
    switch (section) {
      case TimelineSection.statusHistory:
        return Icons.history;
      case TimelineSection.documents:
        return Icons.folder;
      case TimelineSection.communications:
        return Icons.chat;
      case TimelineSection.followUps:
        return Icons.assignment_turned_in;
      case TimelineSection.financialProducts:
        return Icons.credit_score;
      case TimelineSection.distributions:
        return Icons.call_split;
      case TimelineSection.operations:
        return Icons.work;
      case TimelineSection.notes:
        return Icons.note_alt;
    }
  }

  Color get color {
    switch (section) {
      case TimelineSection.statusHistory:
        return Colors.blue;
      case TimelineSection.documents:
        return Colors.orange;
      case TimelineSection.communications:
        return Colors.purple;
      case TimelineSection.followUps:
        return Colors.amber;
      case TimelineSection.financialProducts:
        return Colors.teal;
      case TimelineSection.distributions:
        return Colors.indigo;
      case TimelineSection.operations:
        return Colors.green;
      case TimelineSection.notes:
        return Colors.grey;
    }
  }
}

class KanbanColumn {
  final String status;
  final String title;
  final Color color;
  final IconData icon;
  final int order;
  final int slaDays; // أيام SLA لهذه الحالة

  const KanbanColumn({
    required this.status,
    required this.title,
    required this.color,
    required this.icon,
    required this.order,
    this.slaDays = 7,
  });

  static const List<KanbanColumn> defaultColumns = [
    KanbanColumn(status: 'pending', title: 'قيد الانتظار', color: Colors.amber, icon: Icons.hourglass_empty, order: 0, slaDays: 3),
    KanbanColumn(status: 'iscore_inquiry', title: 'استعلام ايسكور', color: Colors.orange, icon: Icons.credit_score, order: 1, slaDays: 5),
    KanbanColumn(status: 'preparing_documents', title: 'تحضير الأوراق', color: Colors.blue, icon: Icons.description, order: 2, slaDays: 7),
    KanbanColumn(status: 'under_review', title: 'قيد المراجعة', color: Colors.purple, icon: Icons.visibility, order: 3, slaDays: 10),
    KanbanColumn(status: 'at_bank', title: 'في البنك', color: Colors.indigo, icon: Icons.account_balance, order: 4, slaDays: 14),
    KanbanColumn(status: 'approved', title: 'مقبول', color: Colors.green, icon: Icons.check_circle, order: 5, slaDays: 0),
    KanbanColumn(status: 'rejected', title: 'مرفوض', color: Colors.red, icon: Icons.cancel, order: 6, slaDays: 0),
  ];

  static KanbanColumn? getByStatus(String status) {
    try {
      return defaultColumns.firstWhere((c) => c.status == status);
    } catch (_) {
      return null;
    }
  }

  String getSlaStatus(int daysInStatus) {
    if (slaDays == 0) return '';
    if (daysInStatus > slaDays) return 'متأخر ${daysInStatus - slaDays} يوم';
    if (daysInStatus == slaDays) return 'آخر يوم';
    final remaining = slaDays - daysInStatus;
    return 'متبقي $remaining يوم';
  }

  bool isOverdue(int daysInStatus) => slaDays > 0 && daysInStatus > slaDays;
  bool isDueSoon(int daysInStatus) => slaDays > 0 && daysInStatus >= slaDays - 1 && daysInStatus <= slaDays;
}

class KanbanCard {
  final String id;
  final String clientId;
  final String clientName;
  final String status;
  final double requestedAmount;
  final int creditScore;
  final String representativeName;
  final String? governorate;
  final DateTime createdAt;
  final DateTime statusChangedAt;
  final int daysInCurrentStatus;
  final List<String> tags;
  final bool hasOverdueFollowUp;
  final bool hasPendingDocuments;
  final int pendingFollowUpsCount;

  KanbanCard({
    required this.id,
    required this.clientId,
    required this.clientName,
    required this.status,
    required this.requestedAmount,
    required this.creditScore,
    required this.representativeName,
    this.governorate,
    required this.createdAt,
    required this.statusChangedAt,
    required this.daysInCurrentStatus,
    this.tags = const [],
    this.hasOverdueFollowUp = false,
    this.hasPendingDocuments = false,
    this.pendingFollowUpsCount = 0,
  });

  factory KanbanCard.fromClientModel(ClientModel client) {
    final now = DateTime.now();
    final statusChangedAt = client.updatedAt;
    final daysInStatus = now.difference(statusChangedAt).inDays;

    return KanbanCard(
      id: client.id,
      clientId: client.id,
      clientName: client.fullName,
      status: client.status,
      requestedAmount: client.requestedAmount,
      creditScore: client.creditScore,
      representativeName: client.representativeName ?? 'غير محدد',
      governorate: client.governorate,
      createdAt: client.createdAt,
      statusChangedAt: statusChangedAt,
      daysInCurrentStatus: daysInStatus,
      hasOverdueFollowUp: client.history.any((h) =>
        h.logType == 'follow_up' &&
        h.followUpStatus != 'completed' &&
        h.followUpDate != null &&
        h.followUpDate!.isBefore(now)
      ),
      hasPendingDocuments: client.documents.any((d) => d.status == 'pending'),
      pendingFollowUpsCount: client.history.where((h) =>
        h.logType == 'follow_up' &&
        h.followUpStatus != 'completed'
      ).length,
    );
  }

  KanbanColumn get column => KanbanColumn.getByStatus(status) ?? KanbanColumn.defaultColumns.first;
}

class SmartAlert {
  final String id;
  final AlertType type;
  final AlertSeverity severity;
  final String title;
  final String message;
  final String clientId;
  final String? clientName;
  final DateTime createdAt;
  final bool isRead;
  final VoidCallback? onAction;
  final String? actionLabel;

  SmartAlert({
    required this.id,
    required this.type,
    required this.severity,
    required this.title,
    required this.message,
    required this.clientId,
    this.clientName,
    required this.createdAt,
    this.isRead = false,
    this.onAction,
    this.actionLabel,
  });

  factory SmartAlert.fromClient(ClientModel client) {
    final alerts = <SmartAlert>[];
    final now = DateTime.now();

    // متابعات متأخرة
    for (final log in client.history) {
      if (log.logType == 'follow_up' &&
          log.followUpStatus != 'completed' &&
          log.followUpDate != null &&
          log.followUpDate!.isBefore(now)) {
        alerts.add(SmartAlert(
          id: 'overdue-${log.id}',
          type: AlertType.overdueFollowUp,
          severity: AlertSeverity.high,
          title: 'متابعة متأخرة',
          message: 'المتابعة لـ "${log.notes}" كانت مستحقة في ${_formatDate(log.followUpDate!)}',
          clientId: client.id,
          clientName: client.fullName,
          createdAt: log.followUpDate!,
          actionLabel: 'إكمال الآن',
        ));
      }
    }

    // مستندات معلقة
    final pendingDocs = client.documents.where((d) => d.status == 'pending').toList();
    if (pendingDocs.isNotEmpty) {
      alerts.add(SmartAlert(
        id: 'pending-docs-${client.id}',
        type: AlertType.pendingDocuments,
        severity: AlertSeverity.medium,
        title: 'مستندات معلقة',
        message: '${pendingDocs.length} مستند بانتظار التحقق',
        clientId: client.id,
        clientName: client.fullName,
        createdAt: now,
        actionLabel: 'مراجعة المستندات',
      ));
    }

    // SLA متجاوز
    final column = KanbanColumn.getByStatus(client.status);
    if (column != null && column.slaDays > 0) {
      final daysInStatus = now.difference(client.updatedAt).inDays;
      if (daysInStatus > column.slaDays) {
        alerts.add(SmartAlert(
          id: 'sla-${client.id}',
          type: AlertType.slaBreach,
          severity: AlertSeverity.high,
          title: 'تجاوز مهلة الحالة',
          message: 'العميل في حالة "${column.title}" منذ $daysInStatus يوم (المهلة: ${column.slaDays} أيام)',
          clientId: client.id,
          clientName: client.fullName,
          createdAt: client.updatedAt.add(Duration(days: column.slaDays)),
          actionLabel: 'تحديث الحالة',
        ));
      } else if (daysInStatus >= column.slaDays - 1) {
        alerts.add(SmartAlert(
          id: 'sla-warning-${client.id}',
          type: AlertType.slaWarning,
          severity: AlertSeverity.medium,
          title: 'اقتراب مهلة الحالة',
          message: 'متبقي ${column.slaDays - daysInStatus} يوم لانتهاء مهلة "${column.title}"',
          clientId: client.id,
          clientName: client.fullName,
          createdAt: now,
        ));
      }
    }

    // آي سكور منخفض
    if (client.creditScore < 550) {
      alerts.add(SmartAlert(
        id: 'low-score-${client.id}',
        type: AlertType.lowCreditScore,
        severity: AlertSeverity.medium,
        title: 'تقييم ائتماني منخفض',
        message: 'آي سكور العميل: ${client.creditScore} - قد يصعب الموافقة',
        clientId: client.id,
        clientName: client.fullName,
        createdAt: client.createdAt,
      ));
    }

    // عميل جديد بدون متابعات
    if (client.history.isEmpty) {
      alerts.add(SmartAlert(
        id: 'no-activity-${client.id}',
        type: AlertType.noActivity,
        severity: AlertSeverity.low,
        title: 'بدون نشاط',
        message: 'عميل جديد لم تسجل له أي متابعات أو تواصل',
        clientId: client.id,
        clientName: client.fullName,
        createdAt: client.createdAt,
        actionLabel: 'إضافة متابعة',
      ));
    }

    return alerts.isNotEmpty ? alerts.first : SmartAlert(
      id: 'none-${client.id}',
      type: AlertType.none,
      severity: AlertSeverity.none,
      title: '',
      message: '',
      clientId: client.id,
      clientName: client.fullName,
      createdAt: now,
    );
  }

  static String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  IconData get icon {
    switch (type) {
      case AlertType.overdueFollowUp:
        return Icons.warning_amber;
      case AlertType.pendingDocuments:
        return Icons.description;
      case AlertType.slaBreach:
        return Icons.timer_off;
      case AlertType.slaWarning:
        return Icons.schedule;
      case AlertType.lowCreditScore:
        return Icons.trending_down;
      case AlertType.noActivity:
        return Icons.info_outline;
      case AlertType.none:
        return Icons.check_circle;
    }
  }

  Color get color {
    switch (severity) {
      case AlertSeverity.high:
        return Colors.red;
      case AlertSeverity.medium:
        return Colors.orange;
      case AlertSeverity.low:
        return Colors.blue;
      case AlertSeverity.none:
        return Colors.green;
    }
  }
}

enum AlertType {
  overdueFollowUp,
  pendingDocuments,
  slaBreach,
  slaWarning,
  lowCreditScore,
  noActivity,
  none,
}

enum AlertSeverity {
  high,
  medium,
  low,
  none,
}

extension TimelineEventTypeExtension on TimelineEventType {
  String get arabicName {
    switch (this) {
      case TimelineEventType.statusChange:
        return 'تغيير الحالة';
      case TimelineEventType.documentUpload:
        return 'رفع مستند';
      case TimelineEventType.documentVerified:
        return 'تم التحقق';
      case TimelineEventType.documentRejected:
        return 'رفض مستند';
      case TimelineEventType.callLog:
        return 'مكالمة';
      case TimelineEventType.meeting:
        return 'اجتماع';
      case TimelineEventType.followUp:
        return 'متابعة';
      case TimelineEventType.followUpCompleted:
        return 'متابعة مكتملة';
      case TimelineEventType.followUpOverdue:
        return 'متابعة متأخرة';
      case TimelineEventType.loanAdded:
        return 'قرض جديد';
      case TimelineEventType.loanUpdated:
        return 'تحديث قرض';
      case TimelineEventType.loanRemoved:
        return 'حذف قرض';
      case TimelineEventType.cardAdded:
        return 'بطاقة/طلب جديد';
      case TimelineEventType.cardUpdated:
        return 'تحديث بطاقة/طلب';
      case TimelineEventType.cardRemoved:
        return 'حذف بطاقة/طلب';
      case TimelineEventType.distributionCreated:
        return 'توزيع جديد';
      case TimelineEventType.distributionAccepted:
        return 'توزيع مقبول';
      case TimelineEventType.distributionRejected:
        return 'توزيع مرفوض';
      case TimelineEventType.operationCreated:
        return 'عملية جديدة';
      case TimelineEventType.operationApproved:
        return 'عملية مقبولة';
      case TimelineEventType.operationRejected:
        return 'عملية مرفوضة';
      case TimelineEventType.noteAdded:
        return 'ملاحظة';
      case TimelineEventType.prospectConverted:
        return 'تحويل عميل';
      case TimelineEventType.custom:
        return 'أخرى';
    }
  }
}