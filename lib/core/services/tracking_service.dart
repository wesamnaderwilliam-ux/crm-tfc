import 'package:flutter/foundation.dart';
import 'package:collection/collection.dart';
import '../../models/client_model.dart';
import '../../models/tracking_models.dart';
import '../../models/prospect_model.dart';
import '../../providers/auth_provider.dart';

class TrackingService {
  /// يبني خط زمني موحد للعميل من جميع مصادر البيانات
  static List<TimelineSectionGroup> buildClientTimeline(ClientModel client) {
    final allEvents = <ClientTimelineEvent>[];

    // 1. أحداث من سجل التفاعلات
    for (final log in client.history) {
      allEvents.add(ClientTimelineEvent.fromInteractionLog(log, clientId: client.id));
    }

    // 2. أحداث من تغييرات الحالة (مستخلصة من التاريخ)
    // نبحث عن أحداث تغيير الحالة في التاريخ
    final statusChanges = client.history.where((h) =>
      h.actionType.contains('حالة') || h.actionType.contains('status') || h.logType == 'status_change'
    );
    for (final log in statusChanges) {
      allEvents.add(ClientTimelineEvent.fromInteractionLog(log, clientId: client.id));
    }

    // 3. أحداث المستندات
    for (final doc in client.documents) {
      allEvents.add(ClientTimelineEvent(
        id: 'doc-${doc.id}',
        clientId: client.id,
        timestamp: DateTime.now(), // نحتاج تاريخ الإنشاء من قاعدة البيانات
        type: doc.status == 'verified'
            ? TimelineEventType.documentVerified
            : doc.status == 'rejected'
                ? TimelineEventType.documentRejected
                : TimelineEventType.documentUpload,
        section: TimelineSection.documents,
        title: doc.status == 'verified'
            ? 'تم التحقق من المستند'
            : doc.status == 'rejected'
                ? 'رفض المستند'
                : 'رفع مستند جديد',
        description: '${doc.documentName} - ${_getDocumentStatusArabic(doc.status)}',
        performedBy: 'النظام',
        metadata: {'documentId': doc.id, 'documentName': doc.documentName, 'status': doc.status},
      ));
    }

    // 4. أحداث القروض
    for (final loan in client.existingLoans) {
      allEvents.add(ClientTimelineEvent(
        id: 'loan-${loan.id}',
        clientId: client.id,
        timestamp: DateTime.now(), // نحتاج تاريخ الإنشاء
        type: TimelineEventType.loanAdded,
        section: TimelineSection.financialProducts,
        title: 'إضافة قرض قائم',
        description: '${loan.bankName} - قسط: ${_formatCurrency(loan.installmentValue)}${loan.notes != null ? ' - ${loan.notes}' : ''}',
        performedBy: 'النظام',
        metadata: {'loanId': loan.id, 'bankName': loan.bankName, 'installment': loan.installmentValue},
      ));
    }

    // 5. أحداث البطاقات
    for (final card in client.creditCardsRequests) {
      allEvents.add(ClientTimelineEvent(
        id: 'card-${card.id}',
        clientId: client.id,
        timestamp: DateTime.now(),
        type: TimelineEventType.cardAdded,
        section: TimelineSection.financialProducts,
        title: card.type == 'card' ? 'إضافة بطاقة ائتمانية' : 'إضافة طلب بطاقة',
        description: '${card.bankName} - ${card.type == 'card' ? 'بطاقة' : 'طلب'} - قيمة: ${_formatCurrency(card.value)} - قسط: ${_formatCurrency(card.installment)}',
        performedBy: 'النظام',
        metadata: {'cardId': card.id, 'bankName': card.bankName, 'type': card.type, 'value': card.value},
      ));
    }

    // ترتيب الأحداث تنازلياً (الأحدث أولاً)
    allEvents.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    // تجميع حسب القسم
    final groups = <TimelineSection, List<ClientTimelineEvent>>{};
    for (final event in allEvents) {
      groups.putIfAbsent(event.section, () => []).add(event);
    }

    // تحويل إلى مجموعات مرتبة
    final sectionOrder = [
      TimelineSection.statusHistory,
      TimelineSection.documents,
      TimelineSection.communications,
      TimelineSection.followUps,
      TimelineSection.financialProducts,
      TimelineSection.distributions,
      TimelineSection.operations,
      TimelineSection.notes,
    ];

    return sectionOrder
        .where((section) => groups.containsKey(section) && groups[section]!.isNotEmpty)
        .map((section) => TimelineSectionGroup(section: section, events: groups[section]!))
        .toList();
  }

  /// يحول قائمة عملاء إلى بطاقات كانبان
  static List<KanbanCard> clientsToKanbanCards(List<ClientModel> clients) {
    return clients.map(KanbanCard.fromClientModel).toList();
  }

  /// يجمع بطاقات الكانبان حسب الحالة
  static Map<String, List<KanbanCard>> groupCardsByStatus(List<KanbanCard> cards) {
    final grouped = <String, List<KanbanCard>>{};
    for (final card in cards) {
      grouped.putIfAbsent(card.status, () => []).add(card);
    }
    // ترتيب كل مجموعة: المتأخرين أولاً، ثم الأقدم
    for (final list in grouped.values) {
      list.sort((a, b) {
        // أولوية: متابعة متأخرة > مستندات معلقة > أيام في الحالة (تنازلي)
        if (a.hasOverdueFollowUp != b.hasOverdueFollowUp) {
          return b.hasOverdueFollowUp ? 1 : -1;
        }
        if (a.hasPendingDocuments != b.hasPendingDocuments) {
          return b.hasPendingDocuments ? 1 : -1;
        }
        return b.daysInCurrentStatus.compareTo(a.daysInCurrentStatus);
      });
    }
    return grouped;
  }

  /// يولد تنبيهات ذكية لقائمة عملاء
  static List<SmartAlert> generateAlerts(List<ClientModel> clients) {
    final alerts = <SmartAlert>[];
    for (final client in clients) {
      final clientAlerts = _generateClientAlerts(client);
      alerts.addAll(clientAlerts);
    }
    // ترتيب: عالية الخطورة أولاً، ثم الأحدث
    alerts.sort((a, b) {
      if (a.severity != b.severity) {
        return b.severity.index.compareTo(a.severity.index);
      }
      return b.createdAt.compareTo(a.createdAt);
    });
    return alerts;
  }

  static List<SmartAlert> _generateClientAlerts(ClientModel client) {
    final alerts = <SmartAlert>[];
    final now = DateTime.now();

    // 1. متابعات متأخرة
    for (final log in client.history) {
      if (log.logType == 'follow_up' &&
          log.followUpStatus != 'completed' &&
          log.followUpDate != null &&
          log.followUpDate!.isBefore(now)) {
        final daysOverdue = now.difference(log.followUpDate!).inDays;
        alerts.add(SmartAlert(
          id: 'overdue-${log.id}',
          type: AlertType.overdueFollowUp,
          severity: daysOverdue > 7 ? AlertSeverity.high : AlertSeverity.medium,
          title: 'متابعة متأخرة',
          message: 'متابعة "${log.notes}" متأخرة منذ $daysOverdue يوم',
          clientId: client.id,
          clientName: client.fullName,
          createdAt: log.followUpDate!,
          actionLabel: 'إكمال المتابعة',
        ));
      }
    }

    // 2. متابعات مستحقة اليوم أو غداً
    for (final log in client.history) {
      if (log.logType == 'follow_up' &&
          log.followUpStatus != 'completed' &&
          log.followUpDate != null) {
        final daysDiff = log.followUpDate!.difference(now).inDays;
        if (daysDiff == 0 || daysDiff == 1) {
          alerts.add(SmartAlert(
            id: 'due-${log.id}',
            type: AlertType.slaWarning,
            severity: daysDiff == 0 ? AlertSeverity.high : AlertSeverity.medium,
            title: daysDiff == 0 ? 'متابعة مستحقة اليوم' : 'متابعة مستحقة غداً',
            message: '"${log.notes}" - ${_formatDate(log.followUpDate!)}',
            clientId: client.id,
            clientName: client.fullName,
            createdAt: log.followUpDate!,
            actionLabel: daysDiff == 0 ? 'إكمال الآن' : 'تذكير',
          ));
        }
      }
    }

    // 3. مستندات معلقة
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

    // 4. تجاوز SLA للحالة الحالية
    final column = KanbanColumn.getByStatus(client.status);
    if (column != null && column.slaDays > 0) {
      final daysInStatus = now.difference(client.updatedAt).inDays;
      if (daysInStatus > column.slaDays) {
        alerts.add(SmartAlert(
          id: 'sla-${client.id}',
          type: AlertType.slaBreach,
          severity: AlertSeverity.high,
          title: 'تجاوز مهلة الحالة',
          message: 'العميل في "${column.title}" منذ $daysInStatus يوم (المهلة: ${column.slaDays} أيام)',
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

    // 5. آي سكور منخفض
    if (client.creditScore < 550) {
      alerts.add(SmartAlert(
        id: 'low-score-${client.id}',
        type: AlertType.lowCreditScore,
        severity: AlertSeverity.medium,
        title: 'تقييم ائتماني منخفض',
        message: 'آي سكور: ${client.creditScore} - قد يصعب الموافقة',
        clientId: client.id,
        clientName: client.fullName,
        createdAt: client.createdAt,
      ));
    }

    // 6. عميل جديد بدون نشاط
    final hasAnyActivity = client.history.isNotEmpty ||
        client.documents.isNotEmpty ||
        client.existingLoans.isNotEmpty ||
        client.creditCardsRequests.isNotEmpty;
    if (!hasAnyActivity) {
      alerts.add(SmartAlert(
        id: 'no-activity-${client.id}',
        type: AlertType.noActivity,
        severity: AlertSeverity.low,
        title: 'عميل بدون نشاط',
        message: 'لم تسجل أي متابعات أو مستندات أو منتجات مالية',
        clientId: client.id,
        clientName: client.fullName,
        createdAt: client.createdAt,
        actionLabel: 'بدء المتابعة',
      ));
    }

    // 7. مبلغ مطلوب عالي مع آي سكور منخفض
    if (client.requestedAmount > 500000 && client.creditScore < 650) {
      alerts.add(SmartAlert(
        id: 'high-amount-low-score-${client.id}',
        type: AlertType.lowCreditScore,
        severity: AlertSeverity.high,
        title: 'مخاطر عالية: مبلغ كبير + سكور منخفض',
        message: 'مبلغ ${_formatCurrency(client.requestedAmount)} مع آي سكور ${client.creditScore}',
        clientId: client.id,
        clientName: client.fullName,
        createdAt: client.createdAt,
      ));
    }

    return alerts;
  }

  /// يحسب الحالة المقترحة التالية بناءً على الحالة الحالية والمنطق
  static String? suggestNextStatus(String currentStatus, ClientModel client) {
    final statusFlow = [
      'pending',
      'iscore_inquiry',
      'preparing_documents',
      'under_review',
      'at_bank',
      'approved',
    ];

    final currentIndex = statusFlow.indexOf(currentStatus);
    if (currentIndex == -1 || currentIndex >= statusFlow.length - 1) {
      return null; // لا يوجد حالة تالية أو حالة نهائية
    }

    // فحص الشروط للانتقال
    final nextStatus = statusFlow[currentIndex + 1];

    switch (nextStatus) {
      case 'iscore_inquiry':
        return nextStatus; // يمكن دائماً طلب ايسكور
      case 'preparing_documents':
        // يحتاج مستندات أساسية
        final hasId = client.documents.any((d) => d.documentName.contains('هوية') && d.status == 'verified');
        final hasSalary = client.documents.any((d) => d.documentName.contains('راتب') && d.status == 'verified');
        return (hasId && hasSalary) ? nextStatus : null;
      case 'under_review':
        // يحتاج جميع المستندات مكتملة
        final allVerified = client.documents.every((d) => d.status == 'verified');
        return allVerified ? nextStatus : null;
      case 'at_bank':
        return nextStatus; // جاهز للإرسال للبنك
      case 'approved':
        return nextStatus; // قرار البنك
      default:
        return nextStatus;
    }
  }

  /// يحصل على إحصائيات الكانبان
  static KanbanStats getKanbanStats(List<KanbanCard> cards) {
    final grouped = groupCardsByStatus(cards);
    final columns = KanbanColumn.defaultColumns;

    final columnStats = columns.map((col) {
      final columnCards = grouped[col.status] ?? [];
      final overdue = columnCards.where((c) => col.isOverdue(c.daysInCurrentStatus)).length;
      final dueSoon = columnCards.where((c) => col.isDueSoon(c.daysInCurrentStatus)).length;
      final totalAmount = columnCards.fold(0.0, (sum, c) => sum + c.requestedAmount);

      return KanbanColumnStats(
        column: col,
        count: columnCards.length,
        totalAmount: totalAmount,
        overdueCount: overdue,
        dueSoonCount: dueSoon,
        avgDaysInStatus: columnCards.isEmpty
            ? 0
            : columnCards.fold(0, (sum, c) => sum + c.daysInCurrentStatus) / columnCards.length,
      );
    }).toList();

    return KanbanStats(
      totalCards: cards.length,
      totalAmount: cards.fold(0.0, (sum, c) => sum + c.requestedAmount),
      columnStats: columnStats,
      overdueFollowUps: cards.where((c) => c.hasOverdueFollowUp).length,
      pendingDocuments: cards.where((c) => c.hasPendingDocuments).length,
    );
  }

  /// بحث متقدم في بطاقات الكانبان
  static List<KanbanCard> searchKanbanCards(
    List<KanbanCard> cards, {
    String? query,
    List<String>? statuses,
    List<String>? representatives,
    List<String>? governorates,
    int? minCreditScore,
    int? maxCreditScore,
    double? minAmount,
    double? maxAmount,
    bool? hasOverdueFollowUp,
    bool? hasPendingDocuments,
    int? maxDaysInStatus,
  }) {
    return cards.where((card) {
      if (query != null && query.isNotEmpty) {
        final q = query.toLowerCase();
        if (!card.clientName.toLowerCase().contains(q) &&
            !card.clientId.toLowerCase().contains(q) &&
            !card.representativeName.toLowerCase().contains(q) &&
            !(card.governorate?.toLowerCase().contains(q) ?? false)) {
          return false;
        }
      }
      if (statuses != null && statuses.isNotEmpty && !statuses.contains(card.status)) return false;
      if (representatives != null && representatives.isNotEmpty && !representatives.contains(card.representativeName)) return false;
      if (governorates != null && governorates.isNotEmpty && card.governorate != null && !governorates.contains(card.governorate)) return false;
      if (minCreditScore != null && card.creditScore < minCreditScore) return false;
      if (maxCreditScore != null && card.creditScore > maxCreditScore) return false;
      if (minAmount != null && card.requestedAmount < minAmount) return false;
      if (maxAmount != null && card.requestedAmount > maxAmount) return false;
      if (hasOverdueFollowUp == true && !card.hasOverdueFollowUp) return false;
      if (hasPendingDocuments == true && !card.hasPendingDocuments) return false;
      if (maxDaysInStatus != null && card.daysInCurrentStatus > maxDaysInStatus) return false;
      return true;
    }).toList();
  }

  static String _getDocumentStatusArabic(String status) {
    switch (status) {
      case 'verified': return 'محقق';
      case 'rejected': return 'مرفوض';
      case 'pending': return 'معلق';
      default: return status;
    }
  }

  static String _formatCurrency(double value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(0)}K';
    }
    return value.toStringAsFixed(0);
  }

  static String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}

class KanbanColumnStats {
  final KanbanColumn column;
  final int count;
  final double totalAmount;
  final int overdueCount;
  final int dueSoonCount;
  final double avgDaysInStatus;

  KanbanColumnStats({
    required this.column,
    required this.count,
    required this.totalAmount,
    required this.overdueCount,
    required this.dueSoonCount,
    required this.avgDaysInStatus,
  });

  bool get hasIssues => overdueCount > 0 || dueSoonCount > 0;
}

class KanbanStats {
  final int totalCards;
  final double totalAmount;
  final List<KanbanColumnStats> columnStats;
  final int overdueFollowUps;
  final int pendingDocuments;

  KanbanStats({
    required this.totalCards,
    required this.totalAmount,
    required this.columnStats,
    required this.overdueFollowUps,
    required this.pendingDocuments,
  });

  int get totalOverdue => columnStats.fold(0, (sum, s) => sum + s.overdueCount);
  int get totalDueSoon => columnStats.fold(0, (sum, s) => sum + s.dueSoonCount);
}