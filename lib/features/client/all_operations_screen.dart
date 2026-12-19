import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../../core/theme.dart';
import '../../core/supabase_config.dart';
import '../../providers/auth_provider.dart';
import '../../providers/client_provider.dart';
import '../../providers/employees_provider.dart';
import '../../core/utils/client_visibility_helper.dart';
import '../../core/widgets/toggleable_filter_panel.dart';
import '../../core/widgets/interactive_hover_card.dart';

class AllOperationsScreen extends ConsumerStatefulWidget {
  final Function(String) onViewClient;
  final bool bankEmployeeMode;
  const AllOperationsScreen({
    super.key,
    required this.onViewClient,
    this.bankEmployeeMode = false,
  });

  @override
  ConsumerState<AllOperationsScreen> createState() => _AllOperationsScreenState();
}

class _AllOperationsScreenState extends ConsumerState<AllOperationsScreen> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _operations = [];

  // Filters
  String _selectedBankFilter = 'all';
  String _selectedEmployeeFilter = 'all';
  String _selectedStatusFilter = 'all';
  DateTimeRange? _transferDateRange;
  DateTimeRange? _approvalDateRange;

  final Map<String, String> _statusNames = {
    'all': 'كل الحالات',
    'working': 'يتم العمل ⚙️',
    'approved': 'موافقة ✅',
    'rejected': 'رفض ❌',
  };

  @override
  void initState() {
    super.initState();
    _loadAllOperations();
  }

  Future<void> _loadAllOperations() async {
    setState(() {
      _isLoading = true;
    });

    try {
      if (!SupabaseConfig.isInitialized) {
        await Future.delayed(const Duration(milliseconds: 600));
        setState(() {
          _operations = [
            {
              'id': 'mock-op-1',
              'client_id': 'mock-client-1',
              'client_name': 'عميل تجريبي',
              'bank_name': 'البنك الأهلي',
              'program_name': 'برنامج تمويل شخصي',
              'employee_name': 'محمد أحمد',
              'requested_amount': 500000.0,
              'status': 'working',
              'transfer_date': DateTime.now().toIso8601String(),
              'approval_date': null,
              'approved_amount': null,
            },
          ];
          _isLoading = false;
        });
        return;
      }

      final authState = ref.read(authProvider);
      final bool isUserAdmin = authState.role == 'admin';
      final bool isBankEmployee = authState.role == 'bank_employee';
      final String empName = authState.fullName.trim();

      // Build query - filter server-side by employee_name for bank_employee
      var query = SupabaseConfig.client
          .from('operation_entries')
          .select('''
            id,
            client_id,
            bank_name,
            program_name,
            employee_name,
            requested_amount,
            status,
            transfer_date,
            approval_date,
            approved_amount,
            clients ( full_name )
          ''');

      final response = await query.order('transfer_date', ascending: false);

      final List<dynamic> rows = response as List<dynamic>;
      final List<Map<String, dynamic>> loaded = rows.map((r) {
        final clientData = r['clients'] as Map<String, dynamic>?;
        final rawEmpName = r['employee_name'] ?? 'لم يحدد';
        final cleanEmpName = isUserAdmin
            ? rawEmpName
            : rawEmpName.toString().replaceAll(RegExp(r'[-–—\s]*\b0\d{8,12}\b'), '').trim();

        return {
          'id': r['id'],
          'client_id': r['client_id'],
          'client_name': clientData != null ? clientData['full_name'] : 'عميل غير معروف',
          'bank_name': r['bank_name'] ?? 'بنك غير معروف',
          'program_name': r['program_name'] ?? 'برنامج غير معروف',
          'employee_name': cleanEmpName,
          'requested_amount': (r['requested_amount'] as num?)?.toDouble() ?? 0.0,
          'status': r['status'] ?? 'working',
          'transfer_date': r['transfer_date'],
          'approval_date': r['approval_date'],
          'approved_amount': (r['approved_amount'] as num?)?.toDouble(),
        };
      }).where((op) {
        if (!isBankEmployee) return true;
        final opEmp = (op['employee_name']?.toString() ?? '').trim().toLowerCase();
        final userFull = authState.fullName.trim().toLowerCase();

        final matchesEmp = userFull.isNotEmpty && opEmp.isNotEmpty && (opEmp.contains(userFull) || userFull.contains(opEmp));

        return matchesEmp;
      }).toList();

      // ترتيب من الأجدد للأقدم — العمليات بدون تاريخ تحويل تنزل لآخر القائمة
      loaded.sort((a, b) {
        final String? dateA = a['transfer_date'] as String?;
        final String? dateB = b['transfer_date'] as String?;
        if (dateA == null && dateB == null) return 0;
        if (dateA == null) return 1;
        if (dateB == null) return -1;
        return dateB.compareTo(dateA);
      });

      if (mounted) {
        setState(() {
          _operations = loaded;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading all operations: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("خطأ في تحميل العمليات: $e", textAlign: TextAlign.right),
            backgroundColor: TfcColors.error,
          ),
        );
      }
    }
  }

  Future<void> _updateOperationStatus(String id, String newStatus) async {
    try {
      final Map<String, dynamic> updates = {'status': newStatus};
      if (newStatus == 'approved' || newStatus == 'rejected') {
        updates['approval_date'] = DateTime.now().toIso8601String();
      }
      if (newStatus == 'working') {
        updates['approval_date'] = null;
        updates['approved_amount'] = null;
      }

      if (SupabaseConfig.isInitialized) {
        await SupabaseConfig.client
            .from('operation_entries')
            .update(updates)
            .eq('id', id);
      }

      setState(() {
        final idx = _operations.indexWhere((d) => d['id'] == id);
        if (idx != -1) {
          _operations[idx]['status'] = newStatus;
          if (newStatus == 'approved' || newStatus == 'rejected') {
            _operations[idx]['approval_date'] = DateTime.now().toIso8601String();
          }
          if (newStatus == 'working') {
            _operations[idx]['approval_date'] = null;
            _operations[idx]['approved_amount'] = null;
          }
        }
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("تم تحديث حالة العملية بنجاح", textAlign: TextAlign.right),
            backgroundColor: TfcColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("خطأ أثناء التحديث: $e", textAlign: TextAlign.right),
            backgroundColor: TfcColors.error,
          ),
        );
      }
    }
  }

  String _formatNumber(double n) {
    if (n == n.truncateToDouble()) return n.toInt().toString();
    return n.toStringAsFixed(2);
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return '—';
    try {
      final d = DateTime.parse(dateStr);
      return '${d.day}/${d.month}/${d.year}';
    } catch (_) {
      return '—';
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final isAdmin = authState.role == 'admin' || authState.role == 'manager';
    final isStrictAdmin = authState.role == 'admin';
    final clientState = ref.watch(clientProvider);
    final employeesState = ref.watch(employeesProvider);
    final visibleClients = ClientVisibilityHelper.filterClients(
      clients: clientState.clients,
      authState: authState,
      allEmployees: employeesState.employees,
    );
    final allowedClientIds = visibleClients.map((c) => c.id).toSet();

    // Collect unique banks and employees for filter dropdowns
    final uniqueBanks = <String, String>{};
    final uniqueEmployees = <String, String>{};
    for (var op in _operations) {
      if (allowedClientIds.contains(op['client_id'])) {
        final bankName = op['bank_name'] as String? ?? '';
        if (bankName.isNotEmpty) uniqueBanks[bankName] = bankName;
        final empName = op['employee_name'] as String? ?? '';
        if (empName.isNotEmpty) uniqueEmployees[empName] = empName;
      }
    }

    // Apply Filters and Client Visibility restrictions
    final filtered = _operations.where((d) {
      if (!allowedClientIds.contains(d['client_id'])) {
        return false;
      }
      if (_selectedBankFilter != 'all' && d['bank_name'] != _selectedBankFilter) {
        return false;
      }
      if (_selectedEmployeeFilter != 'all' && d['employee_name'] != _selectedEmployeeFilter) {
        return false;
      }
      if (_selectedStatusFilter != 'all' && d['status'] != _selectedStatusFilter) {
        return false;
      }
      if (_transferDateRange != null) {
        final td = DateTime.tryParse(d['transfer_date']?.toString() ?? '');
        if (td == null) return false;
        final dOnly = DateTime(td.year, td.month, td.day);
        final start = DateTime(_transferDateRange!.start.year, _transferDateRange!.start.month, _transferDateRange!.start.day);
        final end = DateTime(_transferDateRange!.end.year, _transferDateRange!.end.month, _transferDateRange!.end.day);
        if (dOnly.isBefore(start) || dOnly.isAfter(end)) return false;
      }
      if (_approvalDateRange != null) {
        final ad = DateTime.tryParse(d['approval_date']?.toString() ?? '');
        if (ad == null) return false;
        final dOnly = DateTime(ad.year, ad.month, ad.day);
        final start = DateTime(_approvalDateRange!.start.year, _approvalDateRange!.start.month, _approvalDateRange!.start.day);
        final end = DateTime(_approvalDateRange!.end.year, _approvalDateRange!.end.month, _approvalDateRange!.end.day);
        if (dOnly.isBefore(start) || dOnly.isAfter(end)) return false;
      }
      return true;
    }).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            toolbarHeight: 44,
            title: Text(
              "العمليات العامة",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: isMobile ? 16 : 18),
            ),
            centerTitle: false,
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh, color: TfcColors.primary, size: 20),
                onPressed: _loadAllOperations,
                tooltip: "تحديث البيانات",
              )
            ],
          ),
          body: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 10.0 : 16.0,
              vertical: isMobile ? 8.0 : 10.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
            // Filters Card
            ToggleableFilterPanel(
              title: "تصفية وتصفح العمليات 🔍",
              activeFilterCount: (_selectedBankFilter != 'all' ? 1 : 0) +
                  (_selectedEmployeeFilter != 'all' ? 1 : 0) +
                  (_selectedStatusFilter != 'all' ? 1 : 0) +
                  (_transferDateRange != null ? 1 : 0) +
                  (_approvalDateRange != null ? 1 : 0),
              onResetFilter: () {
                setState(() {
                  _selectedBankFilter = 'all';
                  _selectedEmployeeFilter = 'all';
                  _selectedStatusFilter = 'all';
                  _transferDateRange = null;
                  _approvalDateRange = null;
                });
              },
              filterContent: LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 600;
                  final children = [
                    // Bank Filter
                    Expanded(
                      flex: isWide ? 1 : 0,
                      child: _buildFilterDropdown(
                        value: _selectedBankFilter,
                        hint: "كل البنوك",
                        items: [
                          const DropdownMenuItem(value: 'all', child: Text("كل البنوك", textDirection: TextDirection.rtl)),
                          ...uniqueBanks.entries.map((e) => DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value, textDirection: TextDirection.rtl),
                              ))
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedBankFilter = val);
                        },
                      ),
                    ),
                    if (isAdmin || authState.role == 'bank_employee') ...[
                      if (!isWide) const SizedBox(height: 12),
                      if (isWide) const SizedBox(width: 12),

                      // Employee Filter
                      Expanded(
                        flex: isWide ? 1 : 0,
                        child: _buildFilterDropdown(
                          value: _selectedEmployeeFilter,
                          hint: "كل مسؤولي البنوك",
                          items: [
                            const DropdownMenuItem(value: 'all', child: Text("كل مسؤولي البنوك", textDirection: TextDirection.rtl)),
                            ...uniqueEmployees.entries.map((e) => DropdownMenuItem(
                                  value: e.key,
                                  child: Text(e.value, textDirection: TextDirection.rtl),
                                ))
                          ],
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedEmployeeFilter = val);
                          },
                        ),
                      ),
                    ],
                    if (!isWide) const SizedBox(height: 12),
                    if (isWide) const SizedBox(width: 12),

                    // Status Filter
                    Expanded(
                      flex: isWide ? 1 : 0,
                      child: _buildFilterDropdown(
                        value: _selectedStatusFilter,
                        hint: "كل الحالات",
                        items: _statusNames.entries
                            .map((e) => DropdownMenuItem(
                                  value: e.key,
                                  child: Text(e.value, textDirection: TextDirection.rtl),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedStatusFilter = val);
                        },
                      ),
                    ),
                  ];

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      isWide
                          ? Row(textDirection: TextDirection.rtl, children: children)
                          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        textDirection: TextDirection.rtl,
                        children: [
                          _buildDateRangeButton(
                            label: "تاريخ التحويل",
                            range: _transferDateRange,
                            onPick: () async {
                              final picked = await showDateRangePicker(
                                context: context,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2030),
                                initialDateRange: _transferDateRange,
                              );
                              if (picked != null) setState(() => _transferDateRange = picked);
                            },
                            onClear: () => setState(() => _transferDateRange = null),
                          ),
                          _buildDateRangeButton(
                            label: "تاريخ الموافقة",
                            range: _approvalDateRange,
                            onPick: () async {
                              final picked = await showDateRangePicker(
                                context: context,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2030),
                                initialDateRange: _approvalDateRange,
                              );
                              if (picked != null) setState(() => _approvalDateRange = picked);
                            },
                            onClear: () => setState(() => _approvalDateRange = null),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 20),

            // Operations List/Table
            Expanded(
              child: _isLoading
                  ? Skeletonizer(
                      enabled: true,
                      child: GridView.count(
                        crossAxisCount: 3,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        padding: const EdgeInsets.all(12),
                        children: List.generate(
                          3,
                          (_) => Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: TfcColors.surfaceDim,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                CircleAvatar(radius: 24),
                                SizedBox(height: 10),
                                Text("حالة العملية"),
                                SizedBox(height: 6),
                                Text("00 عملية"),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  : filtered.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.assignment_turned_in_outlined,
                                  color: TfcColors.outline.withValues(alpha: 0.3), size: 48),
                              const SizedBox(height: 12),
                              const Text(
                                "لا توجد عمليات مطابقة للتصفية المحددة.",
                                style: TextStyle(color: TfcColors.outline, fontSize: 14),
                              ),
                            ],
                          ),
                        )
                      : _buildStatusIconsGrid(filtered, isStrictAdmin),
            ),
          ],
        ),
      ),
    );
  },
);
  }

  Widget _buildFilterDropdown({
    required String value,
    required String hint,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DropdownButtonFormField<String>(
        value: value,
        dropdownColor: TfcColors.surfaceDim,
        style: const TextStyle(color: Colors.white, fontSize: 13),
        decoration: InputDecoration(
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.03),
          contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
          ),
        ),
        items: items,
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildDesktopTable(List<Map<String, dynamic>> data, bool isAdmin) {
    final authState = ref.read(authProvider);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderColor: Colors.white.withValues(alpha: 0.03),
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            horizontalMargin: 12,
            columnSpacing: 20,
            headingRowColor: WidgetStateProperty.all(Colors.white.withValues(alpha: 0.02)),
            dataRowMaxHeight: 60,
            columns: [
              const DataColumn(label: Text("العميل", style: TextStyle(fontWeight: FontWeight.bold, color: TfcColors.primary))),
              const DataColumn(label: Text("البنك", style: TextStyle(fontWeight: FontWeight.bold))),
              const DataColumn(label: Text("البرنامج", style: TextStyle(fontWeight: FontWeight.bold))),
              if (isAdmin || authState.role == 'bank_employee')
                const DataColumn(label: Text("المسؤول بالبنك", style: TextStyle(fontWeight: FontWeight.bold))),
              const DataColumn(label: Text("المبلغ المطلوب", style: TextStyle(fontWeight: FontWeight.bold))),
              const DataColumn(label: Text("تاريخ التحويل", style: TextStyle(fontWeight: FontWeight.bold))),
              const DataColumn(label: Text("الحالة", style: TextStyle(fontWeight: FontWeight.bold))),
              const DataColumn(label: Text("مبلغ الموافقة", style: TextStyle(fontWeight: FontWeight.bold))),
              const DataColumn(label: Text("الإجراء", style: TextStyle(fontWeight: FontWeight.bold))),
            ],
            rows: data.map((d) {
              return DataRow(
                cells: [
                  DataCell(
                    InkWell(
                      onTap: () => widget.onViewClient(d['client_id']),
                      child: Text(
                        d['client_name'],
                        style: const TextStyle(
                          color: TfcColors.primary,
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ),
                  DataCell(Text(d['bank_name'])),
                  DataCell(Text(d['program_name'])),
                  if (isAdmin || authState.role == 'bank_employee')
                    DataCell(Text(d['employee_name'])),
                  DataCell(Text("${_formatNumber(d['requested_amount'])} ج.م")),
                  DataCell(Text(_formatDate(d['transfer_date']))),
                  DataCell(_buildStatusChip(d['status'])),
                  DataCell(Text(
                    d['approved_amount'] != null
                        ? "${_formatNumber(d['approved_amount'])} ج.م"
                        : "—",
                  )),
                  DataCell(
                    (isAdmin || authState.role == 'bank_employee')
                        ? _buildStatusActionsDropdown(d['id'], d['status'])
                        : const Text("—", style: TextStyle(color: TfcColors.outline)),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusIconsGrid(List<Map<String, dynamic>> data, bool isAdmin) {
    final inProgress = data.where((e) => e['status'] != 'approved' && e['status'] != 'rejected').toList();
    final approved = data.where((e) => e['status'] == 'approved').toList();
    final rejected = data.where((e) => e['status'] == 'rejected').toList();

    final groups = [
      (
        label: 'يتم العمل',
        icon: Icons.hourglass_top,
        color: TfcColors.warning,
        items: inProgress,
      ),
      (
        label: 'موافقة',
        icon: Icons.check_circle,
        color: TfcColors.success,
        items: approved,
      ),
      (
        label: 'رفض',
        icon: Icons.cancel,
        color: TfcColors.error,
        items: rejected,
      ),
    ];

    return GridView.builder(
      padding: const EdgeInsets.only(bottom: 16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 260,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 1.15,
      ),
      itemCount: groups.length,
      itemBuilder: (context, index) {
        final g = groups[index];
        return Material(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _openStatusOperationsDialog(
              title: g.label,
              icon: g.icon,
              color: g.color,
              items: g.items,
              isAdmin: isAdmin,
            ),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: g.color.withValues(alpha: 0.6),
                  width: 1.5,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: g.color.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(g.icon, color: g.color, size: 30),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    g.label,
                    style: TextStyle(
                      color: g.color,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${g.items.length} عملية',
                    style: const TextStyle(
                      color: TfcColors.outline,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _openStatusOperationsDialog({
    required String title,
    required IconData icon,
    required Color color,
    required List<Map<String, dynamic>> items,
    required bool isAdmin,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Theme.of(ctx).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: SizedBox(
          width: (MediaQuery.of(ctx).size.width - 32).clamp(0.0, 900.0),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.85,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: color.withValues(alpha: 0.3)),
                    ),
                  ),
                  child: Row(
                    textDirection: TextDirection.rtl,
                    children: [
                      Icon(icon, color: color, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '$title (${items.length})',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close),
                        tooltip: 'إغلاق',
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: items.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(32),
                          child: Text(
                            'لا توجد عمليات في هذه الحالة',
                            style: TextStyle(color: TfcColors.outline),
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: _buildMobileCards(items, isAdmin, shrinkWrap: true),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileCards(List<Map<String, dynamic>> data, bool isAdmin, {bool shrinkWrap = false}) {
    final authState = ref.read(authProvider);
    return ListView.builder(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      itemCount: data.length,
      itemBuilder: (context, index) {
        final d = data[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          child: GlassCard(
            padding: const EdgeInsets.all(16),
            borderColor: _getStatusColor(d['status']).withValues(alpha: 0.15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  textDirection: TextDirection.rtl,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: InkWell(
                        onTap: () => widget.onViewClient(d['client_id']),
                        child: Text(
                          d['client_name'],
                          style: const TextStyle(
                            color: TfcColors.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            decoration: TextDecoration.underline,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    _buildStatusChip(d['status']),
                  ],
                ),
                const SizedBox(height: 12),
                _buildInfoRow("البنك", d['bank_name'], Icons.account_balance),
                _buildInfoRow("البرنامج", d['program_name'], Icons.category),
                if (isAdmin || authState.role == 'bank_employee')
                  _buildInfoRow("المسؤول بالبنك", d['employee_name'], Icons.person),
                _buildInfoRow("المبلغ المطلوب", "${_formatNumber(d['requested_amount'])} ج.م", Icons.monetization_on),
                _buildInfoRow("تاريخ التحويل", _formatDate(d['transfer_date']), Icons.calendar_today),
                if (d['approved_amount'] != null)
                  _buildInfoRow("مبلغ الموافقة", "${_formatNumber(d['approved_amount'])} ج.م", Icons.check_circle_outline),
                if (d['approval_date'] != null)
                  _buildInfoRow(
                    d['status'] == 'rejected' ? "تاريخ الرفض" : "تاريخ الموافقة",
                    _formatDate(d['approval_date']),
                    Icons.event_available,
                  ),
                if (isAdmin || authState.role == 'bank_employee') ...[
                  const SizedBox(height: 12),
                  const Divider(color: Colors.white10),
                  const SizedBox(height: 8),
                  Row(
                    textDirection: TextDirection.rtl,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "تغيير الحالة:",
                        style: TextStyle(color: TfcColors.outline, fontSize: 13),
                      ),
                      SizedBox(
                        width: 150,
                        child: _buildStatusActionsDropdown(d['id'], d['status']),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Icon(icon, size: 14, color: TfcColors.outline),
          const SizedBox(width: 6),
          Text("$label: ", style: const TextStyle(color: TfcColors.outline, fontSize: 12)),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
              textDirection: TextDirection.rtl,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    final color = _getStatusColor(status);
    final text = _statusNames[status] ?? status;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'approved':
        return TfcColors.success;
      case 'rejected':
        return TfcColors.error;
      case 'working':
      default:
        return Colors.blueAccent;
    }
  }

  Widget _buildStatusActionsDropdown(String id, String currentStatus) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: currentStatus,
        dropdownColor: TfcColors.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        style: const TextStyle(color: Colors.white, fontSize: 12),
        icon: const Icon(Icons.edit, size: 14, color: TfcColors.primary),
        items: const [
          DropdownMenuItem(value: 'working', child: Text("يتم العمل ⚙️", textDirection: TextDirection.rtl)),
          DropdownMenuItem(value: 'approved', child: Text("موافقة ✅", textDirection: TextDirection.rtl)),
          DropdownMenuItem(value: 'rejected', child: Text("رفض ❌", textDirection: TextDirection.rtl)),
        ],
        onChanged: (val) {
          if (val != null && val != currentStatus) {
            _updateOperationStatus(id, val);
          }
        },
      ),
    );
  }

  Widget _buildDateRangeButton({
    required String label,
    required DateTimeRange? range,
    required VoidCallback onPick,
    required VoidCallback onClear,
  }) {
    final hasRange = range != null;
    final text = hasRange
        ? "$label: ${range.start.year}-${range.start.month.toString().padLeft(2, '0')}-${range.start.day.toString().padLeft(2, '0')} ← ${range.end.year}-${range.end.month.toString().padLeft(2, '0')}-${range.end.day.toString().padLeft(2, '0')}"
        : "$label (من - إلى)";
    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: hasRange ? TfcColors.primary.withValues(alpha: 0.15) : TfcColors.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: hasRange ? TfcColors.primary : Colors.white.withValues(alpha: 0.12),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.date_range_rounded, size: 16, color: hasRange ? TfcColors.primary : Colors.white60),
            const SizedBox(width: 6),
            Text(
              text,
              style: TextStyle(
                color: hasRange ? Colors.white : Colors.white70,
                fontSize: 12,
                fontWeight: hasRange ? FontWeight.bold : FontWeight.normal,
              ),
              textDirection: TextDirection.rtl,
            ),
            if (hasRange) ...[
              const SizedBox(width: 6),
              GestureDetector(
                onTap: onClear,
                child: const Icon(Icons.close_rounded, size: 15, color: Colors.white70),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
