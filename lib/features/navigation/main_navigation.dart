import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/widgets/interactive_hover_card.dart';
import '../../core/utils/web_helper.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/permissions_provider.dart';
import '../../providers/employees_provider.dart';
import '../../providers/client_provider.dart';
import '../../providers/prospects_provider.dart';
import '../../providers/banks_provider.dart';
import '../dashboard/dashboard_screen.dart';
import '../client/new_client_screen.dart';
import '../client/client_details_screen.dart';
import '../client/kanban_board.dart';
import '../../models/client_model.dart';
import '../client/all_distributions_screen.dart';
import '../client/all_operations_screen.dart';
import '../client/invoices_screen.dart';
import '../prospects/prospects_screen.dart';
import '../accounts/accounts_screen.dart';
import '../banks/banks_screen.dart';
import '../settings/settings_screen.dart';
import '../employees/employees_screen.dart';
import '../ai_assistant/ai_assistant_screen.dart';
import '../client/credit_calculator_screen.dart';
import '../reports/reports_screen.dart';

class _NavHistoryEntry {
  final int index;
  final String? clientId;
  final String? aiClientId;
  final bool showNewClientForm;

  _NavHistoryEntry({
    required this.index,
    this.clientId,
    this.aiClientId,
    this.showNewClientForm = false,
  });

  Map<String, dynamic> toJson() => {
    'index': index,
    'clientId': clientId,
    'aiClientId': aiClientId,
    'showNewClientForm': showNewClientForm,
  };

  factory _NavHistoryEntry.fromJson(Map<String, dynamic> json) => _NavHistoryEntry(
    index: json['index'] as int? ?? 0,
    clientId: json['clientId'] as String?,
    aiClientId: json['aiClientId'] as String?,
    showNewClientForm: json['showNewClientForm'] as bool? ?? false,
  );

  bool matches(int idx, String? cId, String? aiId, bool isNew) {
    return index == idx && clientId == cId && aiClientId == aiId && showNewClientForm == isNew;
  }
}

class MainNavigationWrapper extends ConsumerStatefulWidget {
  const MainNavigationWrapper({super.key});

  @override
  ConsumerState<MainNavigationWrapper> createState() =>
      _MainNavigationWrapperState();
}

class _MainNavigationWrapperState extends ConsumerState<MainNavigationWrapper> {
  int _selectedIndex = 0;
  String? _selectedClientId;
  String? _aiClientId;
  bool _showNewClientForm = false;
  ClientModel? _clientToEdit;
  bool _headerVisible = true; // Toggle header visibility

  // Navigation History Stack for "Back" button across ANY section/details/forms
  final List<_NavHistoryEntry> _historyStack = [
    _NavHistoryEntry(index: 0)
  ];

  bool _isRestoringState = false;

  @override
  void initState() {
    super.initState();
    _restoreSavedState();
    listenToPopState(() {
      if (mounted) {
        _restoreStateFromUrlHash();
      }
    });
  }

  // ── Persistent & URL State Sync ───────────────────────────────────────────
  Future<void> _restoreSavedState() async {
    _isRestoringState = true;
    try {
      // 1. First priority: URL hash (e.g. #tab=2&client=123)
      final hash = getUrlHash();
      if (hash.isNotEmpty) {
        if (_applyHashState(hash)) {
          _isRestoringState = false;
          return;
        }
      }

      // 2. Second priority: Local storage (SharedPreferences)
      final prefs = await SharedPreferences.getInstance();
      final savedIdx = prefs.getInt('nav_selected_index');
      final savedClientId = prefs.getString('nav_selected_client_id');
      final savedAiId = prefs.getString('nav_selected_ai_id');
      final savedNewClient = prefs.getBool('nav_show_new_client') ?? false;

      if (savedIdx != null) {
        setState(() {
          _selectedIndex = savedIdx;
          _selectedClientId = (savedClientId != null && savedClientId.isNotEmpty) ? savedClientId : null;
          _aiClientId = (savedAiId != null && savedAiId.isNotEmpty) ? savedAiId : null;
          _showNewClientForm = savedNewClient;
          _historyStack.clear();
          _historyStack.add(_NavHistoryEntry(
            index: _selectedIndex,
            clientId: _selectedClientId,
            aiClientId: _aiClientId,
            showNewClientForm: _showNewClientForm,
          ));
        });
        _syncStateToStorageAndUrl();
      }
    } catch (_) {
    } finally {
      _isRestoringState = false;
    }
  }

  void _restoreStateFromUrlHash() {
    final hash = getUrlHash();
    if (hash.isNotEmpty) {
      _applyHashState(hash);
    }
  }

  bool _applyHashState(String hash) {
    try {
      final uri = Uri.parse('app://tfc?$hash');
      final tabParam = uri.queryParameters['tab'];
      final clientParam = uri.queryParameters['client'];
      final aiParam = uri.queryParameters['ai'];
      final newParam = uri.queryParameters['new'];

      if (tabParam != null) {
        final parsedIdx = int.tryParse(tabParam) ?? 0;
        final cId = (clientParam != null && clientParam.isNotEmpty) ? clientParam : null;
        final aiId = (aiParam != null && aiParam.isNotEmpty) ? aiParam : null;
        final isNew = newParam == '1' || newParam == 'true';

        setState(() {
          _selectedIndex = parsedIdx;
          _selectedClientId = cId;
          _aiClientId = aiId;
          _showNewClientForm = isNew;

          if (_historyStack.isEmpty || !_historyStack.last.matches(parsedIdx, cId, aiId, isNew)) {
            _historyStack.add(_NavHistoryEntry(
              index: parsedIdx,
              clientId: cId,
              aiClientId: aiId,
              showNewClientForm: isNew,
            ));
          }
        });
        _saveToPrefs();
        return true;
      }
    } catch (_) {}
    return false;
  }

  void _syncStateToStorageAndUrl() {
    if (_isRestoringState) return;
    _saveToPrefs();

    // Build URL hash: e.g. tab=2&client=XYZ
    final params = <String>[];
    params.add('tab=$_selectedIndex');
    if (_selectedClientId != null && _selectedClientId!.isNotEmpty) {
      params.add('client=${Uri.encodeComponent(_selectedClientId!)}');
    }
    if (_aiClientId != null && _aiClientId!.isNotEmpty) {
      params.add('ai=${Uri.encodeComponent(_aiClientId!)}');
    }
    if (_showNewClientForm) {
      params.add('new=1');
    }

    setUrlHash(params.join('&'));
  }

  Future<void> _saveToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('nav_selected_index', _selectedIndex);
      if (_selectedClientId != null && _selectedClientId!.isNotEmpty) {
        await prefs.setString('nav_selected_client_id', _selectedClientId!);
      } else {
        await prefs.remove('nav_selected_client_id');
      }
      if (_aiClientId != null && _aiClientId!.isNotEmpty) {
        await prefs.setString('nav_selected_ai_id', _aiClientId!);
      } else {
        await prefs.remove('nav_selected_ai_id');
      }
      await prefs.setBool('nav_show_new_client', _showNewClientForm);
    } catch (_) {}
  }

  void _pushHistory(int index, {String? clientId, String? aiClientId, bool showNew = false}) {
    if (_historyStack.isEmpty || !_historyStack.last.matches(index, clientId, aiClientId, showNew)) {
      _historyStack.add(_NavHistoryEntry(
        index: index,
        clientId: clientId,
        aiClientId: aiClientId,
        showNewClientForm: showNew,
      ));
    }
  }

  void selectClient(String id) {
    final newClientId = id.isEmpty ? null : id;
    setState(() {
      _selectedClientId = newClientId;
      _showNewClientForm = false;
      _clientToEdit = null;
      _aiClientId = null;
      _pushHistory(_selectedIndex, clientId: newClientId);
    });
    _syncStateToStorageAndUrl();
  }

  void selectAiClient(String id) {
    final newAiId = id.isEmpty ? null : id;
    setState(() {
      _selectedClientId = null;
      _aiClientId = newAiId;
      _showNewClientForm = false;
      _clientToEdit = null;
      _pushHistory(_selectedIndex, aiClientId: newAiId);
    });
    _syncStateToStorageAndUrl();
  }

  void openNewClientForm() {
    setState(() {
      _showNewClientForm = true;
      _clientToEdit = null;
      _selectedClientId = null;
      _aiClientId = null;
      _pushHistory(_selectedIndex, showNew: true);
    });
    _syncStateToStorageAndUrl();
  }

  void openEditClientForm(ClientModel client) {
    setState(() {
      _showNewClientForm = true;
      _clientToEdit = client;
      _selectedClientId = null;
      _aiClientId = null;
      _pushHistory(_selectedIndex, showNew: true);
    });
    _syncStateToStorageAndUrl();
  }

  void navigateToTab(int index, {bool isBack = false}) {
    setState(() {
      _selectedClientId = null;
      _aiClientId = null;
      _showNewClientForm = false;
      _clientToEdit = null;
      _selectedIndex = index;
      if (!isBack) {
        _pushHistory(index);
      }
    });
    _syncStateToStorageAndUrl();
  }

  void navigateToLabel(List<_NavItem> items, String label) {
    final idx = items.indexWhere((it) => it.label == label);
    if (idx != -1) {
      navigateToTab(idx);
    }
  }

  void _goBack() {
    if (_historyStack.length > 1) {
      setState(() {
        _historyStack.removeLast();
        final prev = _historyStack.last;
        _selectedIndex = prev.index;
        _selectedClientId = prev.clientId;
        _aiClientId = prev.aiClientId;
        _showNewClientForm = prev.showNewClientForm;
        _clientToEdit = null;
      });
      _syncStateToStorageAndUrl();
    } else if (_selectedIndex != 0 || _selectedClientId != null || _showNewClientForm || _aiClientId != null) {
      _goHome();
    }
  }

  void _goHome() {
    setState(() {
      _historyStack.clear();
      _selectedIndex = 0;
      _selectedClientId = null;
      _aiClientId = null;
      _showNewClientForm = false;
      _clientToEdit = null;
      _historyStack.add(_NavHistoryEntry(index: 0));
    });
    _syncStateToStorageAndUrl();
  }

  Map<String, bool> _resolveEffectivePermissions(
      String userId, String role, Map<String, Map<String, bool>> customPermsState) {
    if (role == 'admin') {
      return EmployeePermissionKeys.defaultsForRole('admin');
    }
    final custom = customPermsState[userId] ?? {};
    return EmployeePermissionKeys.resolve(role, custom);
  }

  void _syncCurrentUserPermissions(String? userId, String role) {
    if (userId == null) return;
    final empState = ref.read(employeesProvider);
    final userEmail = ref.read(authProvider).user?.email;
    final emps = empState.employees.where((e) => e.id == userId || e.email == userEmail);
    if (emps.isNotEmpty) {
      final currentEmp = emps.first;
      if (currentEmp.id.isNotEmpty && currentEmp.customPermissions != null) {
        final inMemory = ref.read(employeeCustomPermissionsProvider);
        if (!inMemory.containsKey(currentEmp.id)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ref.read(employeeCustomPermissionsProvider.notifier).loadForEmployee(
                  currentEmp.id,
                  currentEmp.customPermissions!,
                );
          });
        }
      }
    }
  }

  Widget _buildPillNavBtn({
    required IconData icon,
    required String label,
    required bool isActive,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: isActive ? activeColor.withValues(alpha: 0.15) : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                size: 22,
                color: isActive ? activeColor : Colors.white38,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                color: isActive ? activeColor : Colors.white38,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            if (isActive)
              Container(
                margin: const EdgeInsets.only(top: 2),
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  color: activeColor,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Popover Main Menu Modal
  void _openMainMenuModal(BuildContext context, List<_NavItem> items) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => BackdropFilter(
        filter: ColorFilter.mode(Colors.black.withValues(alpha: 0.7), BlendMode.darken),
        child: Container(
          height: MediaQuery.of(context).size.height * 0.85,
          decoration: const BoxDecoration(
            color: Color(0xFF16162A),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: Color(0xFF6C5CE7), width: 2)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.asset(
                        'assets/images/logo.png',
                        width: 38,
                        height: 38,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF6C5CE7).withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.apps_rounded, color: Color(0xFFA29BFE), size: 22),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "THE FUTURE CLUB 🧭",
                          style: TextStyle(
                            color: Color(0xFFD4AF37),
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          "اختر قسم التصفح والانتقال الأنسب لك",
                          style: TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                      ],
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white70),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white12, height: 1),

              // Theme Quick Switcher Row inside Drawer (1. Classic / 2. Modern / 3. Theme 3 / 4. Theme 4)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () {
                          ref.read(themeProvider.notifier).setTheme(AppThemeMode.defaultTheme);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          decoration: BoxDecoration(
                            color: ref.watch(themeProvider) == AppThemeMode.defaultTheme
                                ? const Color(0xFF6C5CE7)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            "1 🏛️",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: InkWell(
                        onTap: () {
                          ref.read(themeProvider.notifier).setTheme(AppThemeMode.modernTheme);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          decoration: BoxDecoration(
                            color: ref.watch(themeProvider) == AppThemeMode.modernTheme
                                ? const Color(0xFF00E5FF).withValues(alpha: 0.3)
                                : Colors.transparent,
                            border: ref.watch(themeProvider) == AppThemeMode.modernTheme
                                ? Border.all(color: const Color(0xFF00E5FF))
                                : null,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            "2 ✨",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: InkWell(
                        onTap: () {
                          ref.read(themeProvider.notifier).setTheme(AppThemeMode.prototypeTheme);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          decoration: BoxDecoration(
                            color: ref.watch(themeProvider) == AppThemeMode.prototypeTheme
                                ? const Color(0xFF10B981).withValues(alpha: 0.35)
                                : Colors.transparent,
                            border: ref.watch(themeProvider) == AppThemeMode.prototypeTheme
                                ? Border.all(color: const Color(0xFF10B981))
                                : null,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            "3 💎",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: InkWell(
                        onTap: () {
                          ref.read(themeProvider.notifier).setTheme(AppThemeMode.obsidianTheme);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          decoration: BoxDecoration(
                            color: ref.watch(themeProvider) == AppThemeMode.obsidianTheme
                                ? const Color(0xFFE5B842).withValues(alpha: 0.35)
                                : Colors.transparent,
                            border: ref.watch(themeProvider) == AppThemeMode.obsidianTheme
                                ? Border.all(color: const Color(0xFFE5B842))
                                : null,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            "4 👑",
                            style: TextStyle(
                              color: Color(0xFFE5B842),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: 1.15,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final isSelected = _selectedIndex == index && !_showNewClientForm;

                    return InteractiveHoverCard(
                      onTap: () {
                        Navigator.pop(ctx);
                        navigateToTab(index);
                      },
                      glowColor: const Color(0xFF14B8A6),
                      backgroundColor: isSelected
                          ? const Color(0xFF14B8A6).withValues(alpha: 0.16)
                          : Colors.white.withValues(alpha: 0.045),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        decoration: isSelected
                            ? BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFF14B8A6).withValues(alpha: 0.65),
                                  width: 1.1,
                                ),
                              )
                            : null,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(11),
                                color: isSelected
                                    ? const Color(0xFF14B8A6).withValues(alpha: 0.22)
                                    : Colors.white.withValues(alpha: 0.06),
                              ),
                              child: Icon(
                                item.icon,
                                color: isSelected ? const Color(0xFF14B8A6) : const Color(0xFFCBD5E1),
                                size: 20,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              item.label,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isSelected ? Colors.white : const Color(0xFFCBD5E1),
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                fontSize: 10.5,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final customPermsState = ref.watch(employeeCustomPermissionsProvider);
    final rolePerms = ref.watch(permissionsProvider)[authState.role] ??
        RolePermissions.fromDefaults(authState.role);

    final isAdmin = authState.role == 'admin';
    final userId = authState.user?.id ?? '';
    final perms = _resolveEffectivePermissions(userId, authState.role, customPermsState);

    _syncCurrentUserPermissions(authState.user?.id, authState.role);

    final bool isBankEmployee = authState.role == 'bank_employee';

    final List<_NavItem> navItems = [];

    if (isBankEmployee) {
      // 1. تفاصيل وإدارة العملاء (العملاء الموزعين عليه فقط وبدون هاتف)
      navItems.add(_NavItem(
        label: 'تفاصيل وإدارة العملاء',
        icon: Icons.person_search_rounded,
        screen: ClientDetailsScreen(
          key: ValueKey(_selectedClientId ?? 'none'),
          clientId: _selectedClientId,
          onBack: _goBack,
          onClientSelected: selectClient,
          onViewAiAnalysis: null,
          onOpenNewClientForm: null,
          bankEmployeeMode: true,
        ),
      ));

      // 2. التوزيعات العامة (توزيعاتي الخاصة)
      navItems.add(_NavItem(
        label: 'التوزيعات العامة',
        icon: Icons.account_tree_rounded,
        screen: AllDistributionsScreen(
          onViewClient: selectClient,
          bankEmployeeMode: true,
        ),
      ));

      // 3. العمليات (عملياتي الخاصة)
      navItems.add(_NavItem(
        label: 'العمليات',
        icon: Icons.settings_suggest_rounded,
        screen: AllOperationsScreen(
          onViewClient: selectClient,
          bankEmployeeMode: true,
        ),
      ));

      // 4. دليل البنوك والبرامج (كما هو)
      navItems.add(_NavItem(
        label: 'دليل البنوك والبرامج',
        icon: Icons.account_balance_rounded,
        screen: const BanksScreen(),
      ));

    } else {
      // ─── STANDARD MENU FOR ADMIN / MANAGER / COMPANY_EMPLOYEE ──────────────
      // Dashboard (0)
      if (isAdmin || (perms[EmployeePermissionKeys.viewDashboard] ?? true)) {
        navItems.add(_NavItem(
          label: 'لوحة التحكم الرئيسية',
          icon: Icons.analytics_rounded,
          screen: DashboardScreen(onViewClient: selectClient),
        ));
      }

      // Prospects (1)
      final bool showProspects = isAdmin || (perms[EmployeePermissionKeys.viewClients] ?? true);
      if (showProspects) {
        navItems.add(_NavItem(
          label: 'العملاء المحتملين',
          icon: Icons.recent_actors_rounded,
          screen: ProspectsScreen(
            onNavigateToClientDetails: (convertedClientId) {
              selectClient(convertedClientId);
            },
          ),
        ));
      }

      // Kanban Board (2) - Visual Workflow Tracking
      final bool showKanban = isAdmin || (perms[EmployeePermissionKeys.viewClients] ?? true);
      if (showKanban) {
        navItems.add(_NavItem(
          label: 'لوحة كانبان (تتبع بصري)',
          icon: Icons.view_kanban_rounded,
          screen: KanbanBoardScreen(
            onViewClient: selectClient,
            onEditClient: (clientId) {
              final client = ref.read(clientProvider).clients.where((c) => c.id == clientId).firstOrNull;
              if (client != null) openEditClientForm(client);
            },
          ),
        ));
      }

      // Client Details (3)
      final bool showClientDetails = isAdmin || (perms[EmployeePermissionKeys.viewClients] ?? true);
      if (showClientDetails) {
        navItems.add(_NavItem(
          label: 'تفاصيل وإدارة العملاء',
          icon: Icons.person_search_rounded,
          screen: _showNewClientForm
              ? NewClientScreen(
                  clientToEdit: _clientToEdit,
                  onComplete: () {
                    _clientToEdit = null;
                    _goBack();
                  },
                  onClientCreated: (newId) {
                    _clientToEdit = null;
                    selectClient(newId);
                  },
                )
              : ClientDetailsScreen(
                  clientId: _selectedClientId,
                  onBack: _goBack,
                  onClientSelected: selectClient,
                  onViewAiAnalysis: selectAiClient,
                  onOpenNewClientForm: openNewClientForm,
                  onEditClientFull: openEditClientForm,
                ),
        ));
      }

      // All Distributions
      if (isAdmin || (perms[EmployeePermissionKeys.viewClients] ?? true)) {
        navItems.add(_NavItem(
          label: 'التوزيعات العامة',
          icon: Icons.account_tree_rounded,
          screen: AllDistributionsScreen(onViewClient: selectClient),
        ));
      }

      // All Operations
      if (isAdmin || (perms[EmployeePermissionKeys.viewClients] ?? true)) {
        navItems.add(_NavItem(
          label: 'العمليات العامة',
          icon: Icons.settings_suggest_rounded,
          screen: AllOperationsScreen(onViewClient: selectClient),
        ));
      }

      // Invoices - Admin
      if (isAdmin) {
        navItems.add(_NavItem(
          label: 'الفواتير والماليات',
          icon: Icons.receipt_long_rounded,
          screen: InvoicesScreen(onViewClient: selectClient),
        ));
      }

      // Accounts - Admin
      if (isAdmin) {
        navItems.add(_NavItem(
          label: 'الحسابات والميزانية',
          icon: Icons.account_balance_wallet_rounded,
          screen: AccountsScreen(onViewClient: selectClient),
        ));

        // Reports Center - Admin Only
        navItems.add(_NavItem(
          label: 'التقارير والإحصائيات',
          icon: Icons.analytics_rounded,
          screen: ReportsScreen(onViewClient: selectClient),
        ));
      }

      // Banks
      if (isAdmin || (perms[EmployeePermissionKeys.viewBanks] ?? true)) {
        navItems.add(_NavItem(
          label: 'دليل البنوك والبرامج',
          icon: Icons.account_balance_rounded,
          screen: const BanksScreen(),
        ));
      }

      // AI Assistant
      navItems.add(_NavItem(
        label: 'المساعد الذكي (AI)',
        icon: Icons.psychology_rounded,
        screen: AiAssistantScreen(initialClientId: _aiClientId),
      ));

      // Employees
      if (isAdmin || (perms[EmployeePermissionKeys.viewEmployees] ?? false)) {
        navItems.add(_NavItem(
          label: 'موظفي الشركة',
          icon: Icons.groups_rounded,
          screen: const EmployeesScreen(),
        ));
      }

      // Settings
      if (isAdmin || rolePerms.canManageRoles || (perms[EmployeePermissionKeys.viewSettings] ?? false)) {
        navItems.add(_NavItem(
          label: 'الإعدادات والصلاحيات',
          icon: Icons.settings_rounded,
          screen: const SettingsScreen(),
        ));
      }
    }

    // Ensure index matches if navigating to client details
    if (_selectedClientId != null || _showNewClientForm) {
      final detailsIdx = navItems.indexWhere((item) => item.label == 'تفاصيل وإدارة العملاء');
      if (detailsIdx != -1 && _selectedIndex != detailsIdx) {
        _selectedIndex = detailsIdx;
        _pushHistory(_selectedIndex, clientId: _selectedClientId, showNew: _showNewClientForm);
      }
    }

    // Ensure index matches if navigating to AI assistant
    if (_aiClientId != null) {
      final aiIdx = navItems.indexWhere((item) => item.label == 'المساعد الذكي (AI)');
      if (aiIdx != -1 && _selectedIndex != aiIdx) {
        _selectedIndex = aiIdx;
        _pushHistory(_selectedIndex, aiClientId: _aiClientId);
      }
    }

    if (_selectedIndex >= navItems.length) {
      _selectedIndex = navItems.isNotEmpty ? navItems.length - 1 : 0;
    }

    final currentNavItem = navItems.isNotEmpty ? navItems[_selectedIndex] : null;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _goBack();
      },
      child: LayoutBuilder(
        builder: (context, screenConstraints) {
          final isMobile = screenConstraints.maxWidth < 700;
          final currentTheme = ref.watch(themeProvider);
          final isModern = currentTheme.isModern;

          return Scaffold(
            backgroundColor: Colors.transparent,
            bottomNavigationBar: isMobile
                ? (isModern
                    // Modern Floating Glass Pill Dock
                    ? SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(26),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
                              child: Container(
                                height: 62,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0F1420).withValues(alpha: 0.85),
                                  borderRadius: BorderRadius.circular(26),
                                  border: Border.all(
                                    color: const Color(0xFFD4AF37).withValues(alpha: 0.20),
                                    width: 1.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.50),
                                      blurRadius: 24,
                                      offset: const Offset(0, 8),
                                    ),
                                    BoxShadow(
                                      color: const Color(0xFFD4AF37).withValues(alpha: 0.06),
                                      blurRadius: 16,
                                      spreadRadius: -2,
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                                  children: [
                                    _buildPillNavBtn(
                                      icon: Icons.home_rounded,
                                      label: "الرئيسية",
                                      isActive: _selectedIndex == 0,
                                      activeColor: const Color(0xFFD4AF37),
                                      onTap: _goHome,
                                    ),
                                    _buildPillNavBtn(
                                      icon: Icons.view_kanban_rounded,
                                      label: "كانبان",
                                      isActive: currentNavItem?.label == 'لوحة كانبان (تتبع بصري)',
                                      activeColor: const Color(0xFF00E5FF),
                                      onTap: () => navigateToLabel(navItems, 'لوحة كانبان (تتبع بصري)'),
                                    ),
                                    _buildPillNavBtn(
                                      icon: Icons.person_rounded,
                                      label: "العملاء",
                                      isActive: currentNavItem?.label == 'تفاصيل وإدارة العملاء' || currentNavItem?.label == 'العملاء المحتملين',
                                      activeColor: const Color(0xFF10B981),
                                      onTap: () => navigateToLabel(navItems, 'تفاصيل وإدارة العملاء'),
                                    ),
                                    _buildPillNavBtn(
                                      icon: Icons.swap_horiz_rounded,
                                      label: "التوزيعات",
                                      isActive: currentNavItem?.label == 'التوزيعات العامة',
                                      activeColor: const Color(0xFF10B981),
                                      onTap: () => navigateToLabel(navItems, 'التوزيعات العامة'),
                                    ),
                                    _buildPillNavBtn(
                                      icon: Icons.apps_rounded,
                                      label: "المزيد",
                                      isActive: false,
                                      activeColor: const Color(0xFFD4AF37),
                                      onTap: () => _openMainMenuModal(context, navItems),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                    // Classic Bottom Bar
                    : Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF16162A).withValues(alpha: 0.96),
                          border: const Border(
                            top: BorderSide(color: Colors.white10),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.4),
                              blurRadius: 10,
                              offset: const Offset(0, -2),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: SafeArea(
                          top: false,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.home_rounded),
                                color: _selectedIndex == 0 ? const Color(0xFF00CEC9) : Colors.white60,
                                tooltip: "الرئيسية",
                                onPressed: _goHome,
                              ),
                              IconButton(
                                icon: const Icon(Icons.arrow_back_rounded),
                                color: Colors.amberAccent,
                                tooltip: "رجوع",
                                onPressed: _goBack,
                              ),
                              InkWell(
                                onTap: () => _openMainMenuModal(context, navItems),
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFF6C5CE7), Color(0xFFA29BFE)],
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF6C5CE7).withValues(alpha: 0.4),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.menu_rounded, color: Colors.white, size: 20),
                                      SizedBox(width: 6),
                                      Text(
                                        "الأقسام",
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.calculate_rounded),
                                color: Colors.amberAccent,
                                tooltip: "حاسبة الائتمان",
                                onPressed: () {
                                  showModalBottomSheet(
                                    context: context,
                                    isScrollControlled: true,
                                    backgroundColor: const Color(0xFF16162A),
                                    shape: const RoundedRectangleBorder(
                                      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                                    ),
                                    builder: (ctx) => DraggableScrollableSheet(
                                      initialChildSize: 0.85,
                                      minChildSize: 0.5,
                                      maxChildSize: 0.95,
                                      expand: false,
                                      builder: (_, scrollController) => SingleChildScrollView(
                                        controller: scrollController,
                                        padding: const EdgeInsets.all(16),
                                        child: const CreditCalculatorScreen(),
                                      ),
                                    ),
                                  );
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.refresh_rounded),
                                color: Colors.greenAccent,
                                tooltip: "تحديث",
                                onPressed: () {
                                  final authState = ref.read(authProvider);
                                  ref.read(clientProvider.notifier).fetchClients(bankEmployeeId: authState.bankEmployeeId);
                                  ref.read(prospectsProvider.notifier).fetchProspects();
                                  ref.read(employeesProvider.notifier).fetchEmployees();
                                  ref.invalidate(allBanksProvider);
                                  ref.invalidate(coreProgramsProvider);
                                },
                              ),
                            ],
                          ),
                        ),
                      ))
                : null,
            body: SafeArea(
              child: Column(
                children: [
                  // Universal Top Header
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOut,
                    decoration: BoxDecoration(
                      color: const Color(0xFF16162A).withValues(alpha: 0.95),
                      border: const Border(bottom: BorderSide(color: Colors.white10)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: _headerVisible
                        // ─── Full Header ─────────────────────────────────────
                        ? Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 10 : 14,
                              vertical: isMobile ? 6 : 7,
                            ),
                            child: Row(
                              textDirection: TextDirection.rtl,
                              children: [
                                // Logo
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: Image.asset(
                                    'assets/images/logo.png',
                                    width: isMobile ? 22 : 26,
                                    height: isMobile ? 22 : 26,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                  ),
                                ),
                                const SizedBox(width: 8),

                                // Page title
                                Expanded(
                                  child: Text(
                                    _showNewClientForm
                                        ? "طلب تمويل جديد 📝"
                                        : (currentNavItem?.label ?? "TFC FINANCIAL CONSULTING"),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: isMobile ? 12 : 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textDirection: TextDirection.rtl,
                                  ),
                                ),
                                const SizedBox(width: 6),

                                // On Desktop: Show full menu button and actions
                                if (!isMobile) ...[
                                  // Popover Main Menu
                                  InteractiveHoverCard(
                                    onTap: () => _openMainMenuModal(context, navItems),
                                    glowColor: const Color(0xFF6C5CE7),
                                    backgroundColor: const Color(0xFF6C5CE7).withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(8),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.menu_rounded, color: Color(0xFFA29BFE), size: 18),
                                        SizedBox(width: 6),
                                        Text(
                                          "القائمة الرئيسية",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),

                                  // Back button
                                  InteractiveHoverCard(
                                    onTap: _goBack,
                                    glowColor: Colors.amber,
                                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(10),
                                    padding: const EdgeInsets.all(8),
                                    child: const Tooltip(
                                      message: "عودة للخلف",
                                      child: Icon(Icons.arrow_back_rounded, color: Colors.amber, size: 20),
                                    ),
                                  ),
                                  const SizedBox(width: 6),

                                  // Home button
                                  InteractiveHoverCard(
                                    onTap: _goHome,
                                    glowColor: Colors.cyan,
                                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(10),
                                    padding: const EdgeInsets.all(8),
                                    child: const Tooltip(
                                      message: "الصفحة الرئيسية",
                                      child: Icon(Icons.home_rounded, color: Colors.cyan, size: 20),
                                    ),
                                  ),
                                  const SizedBox(width: 6),

                                  // Credit Calculator
                                  InteractiveHoverCard(
                                    onTap: () {
                                      showModalBottomSheet(
                                        context: context,
                                        isScrollControlled: true,
                                        backgroundColor: const Color(0xFF16162A),
                                        shape: const RoundedRectangleBorder(
                                          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                                        ),
                                        builder: (ctx) => DraggableScrollableSheet(
                                          initialChildSize: 0.85,
                                          minChildSize: 0.5,
                                          maxChildSize: 0.95,
                                          expand: false,
                                          builder: (_, scrollController) => SingleChildScrollView(
                                            controller: scrollController,
                                            padding: const EdgeInsets.all(16),
                                            child: const CreditCalculatorScreen(),
                                          ),
                                        ),
                                      );
                                    },
                                    glowColor: Colors.amberAccent,
                                    backgroundColor: Colors.amber.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(10),
                                    padding: const EdgeInsets.all(8),
                                    child: const Tooltip(
                                      message: "حاسبة الدخل الائتماني 🧮",
                                      child: Icon(Icons.calculate_rounded, color: Colors.amberAccent, size: 20),
                                    ),
                                  ),
                                  const SizedBox(width: 6),

                                  // Global Refresh
                                  InteractiveHoverCard(
                                    onTap: () {
                                      final authState = ref.read(authProvider);
                                      ref.read(clientProvider.notifier).fetchClients(bankEmployeeId: authState.bankEmployeeId);
                                      ref.read(prospectsProvider.notifier).fetchProspects();
                                      ref.read(employeesProvider.notifier).fetchEmployees();
                                      ref.invalidate(allBanksProvider);
                                      ref.invalidate(coreProgramsProvider);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text("جاري تحديث جميع البيانات... ✅", textAlign: TextAlign.right),
                                          duration: Duration(seconds: 2),
                                          backgroundColor: Color(0xFF00CEC9),
                                        ),
                                      );
                                    },
                                    glowColor: Colors.greenAccent,
                                    backgroundColor: Colors.greenAccent.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
                                    padding: const EdgeInsets.all(8),
                                    child: const Tooltip(
                                      message: "تحديث البيانات 🔄",
                                      child: Icon(Icons.refresh_rounded, color: Colors.greenAccent, size: 20),
                                    ),
                                  ),
                                  const SizedBox(width: 8),

                                  // Collapse Header Button
                                  Tooltip(
                                    message: "إخفاء الشريط العلوي",
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(8),
                                      onTap: () => setState(() => _headerVisible = false),
                                      child: Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.06),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Icon(Icons.keyboard_arrow_up_rounded, color: Colors.white38, size: 18),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],

                                // ─── Quick Theme Toggle Button (Windows, Web, Android, iOS) ───
                                Tooltip(
                                  message: "تبديل المظهر (كلاسيكي / مودرن / ثيم 3 / ثيم 4)",
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () {
                                      final notifier = ref.read(themeProvider.notifier);
                                      if (currentTheme == AppThemeMode.defaultTheme) {
                                        notifier.setTheme(AppThemeMode.modernTheme);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text("تم تفعيل: 2. ثيم مودرن (Dark Glass) ✨", textAlign: TextAlign.right),
                                            duration: Duration(seconds: 2),
                                            backgroundColor: Color(0xFF00E5FF),
                                          ),
                                        );
                                      } else if (currentTheme == AppThemeMode.modernTheme) {
                                        notifier.setTheme(AppThemeMode.prototypeTheme);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text("تم تفعيل: 3. ثيم النموذج الكامل (ثيم 3) 💎", textAlign: TextAlign.right),
                                            duration: Duration(seconds: 2),
                                            backgroundColor: Color(0xFF10B981),
                                          ),
                                        );
                                      } else if (currentTheme == AppThemeMode.prototypeTheme) {
                                        notifier.setTheme(AppThemeMode.obsidianTheme);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text("تم تفعيل: 4. ثيم أوبسيديان جولد (ثيم 4) 👑", textAlign: TextAlign.right),
                                            duration: Duration(seconds: 2),
                                            backgroundColor: Color(0xFFE5B842),
                                          ),
                                        );
                                      } else {
                                        notifier.setTheme(AppThemeMode.defaultTheme);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text("تم تفعيل: 1. الثيم الكلاسيكي الافتراضي 🏛️", textAlign: TextAlign.right),
                                            duration: Duration(seconds: 2),
                                            backgroundColor: Color(0xFF6C5CE7),
                                          ),
                                        );
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: currentTheme.isTheme4
                                            ? const Color(0xFFE5B842).withValues(alpha: 0.20)
                                            : (isModern
                                                ? const Color(0xFFD4AF37).withValues(alpha: 0.15)
                                                : Colors.white.withValues(alpha: 0.08)),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: currentTheme.isTheme4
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
                                            currentTheme.isTheme4
                                                ? Icons.workspace_premium_rounded
                                                : (currentTheme.isTheme3
                                                    ? Icons.diamond_rounded
                                                    : (isModern ? Icons.auto_awesome_rounded : Icons.layers_outlined)),
                                            color: currentTheme.isTheme4
                                                ? const Color(0xFFE5B842)
                                                : (currentTheme.isTheme3
                                                    ? const Color(0xFF10B981)
                                                    : (isModern ? const Color(0xFFD4AF37) : const Color(0xFF00CEC9))),
                                            size: 15,
                                          ),
                                          if (!isMobile) ...[
                                            const SizedBox(width: 5),
                                            Text(
                                              currentTheme.isTheme4
                                                  ? "ثيم 4 👑"
                                                  : (currentTheme.isTheme3
                                                      ? "ثيم 3 💎"
                                                      : (isModern ? "مودرن ✨" : "كلاسيك 🏛️")),
                                              style: TextStyle(
                                                color: currentTheme.isTheme4
                                                    ? const Color(0xFFE5B842)
                                                    : (currentTheme.isTheme3
                                                        ? const Color(0xFF10B981)
                                                        : (isModern ? const Color(0xFFD4AF37) : Colors.white70)),
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),

                                // User Avatar or Name tag on Mobile
                                if (isMobile) ...[
                                  IconButton(
                                    icon: const Icon(Icons.menu_open_rounded, color: Color(0xFFA29BFE), size: 22),
                                    tooltip: "القائمة",
                                    onPressed: () => _openMainMenuModal(context, navItems),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                  ),
                                  const SizedBox(width: 10),
                                ],

                                // Logout
                                IconButton(
                                  icon: const Icon(Icons.logout_rounded, color: Colors.redAccent, size: 20),
                                  tooltip: "تسجيل الخروج",
                                  padding: isMobile ? EdgeInsets.zero : const EdgeInsets.all(8),
                                  constraints: isMobile ? const BoxConstraints() : null,
                                  onPressed: () {
                                    ref.read(authProvider.notifier).signOut();
                                  },
                                ),
                              ],
                            ),
                          )
                        // ─── Collapsed Strip ──────────────────────────────────
                  : InkWell(
                      onTap: () => setState(() => _headerVisible = true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF6C5CE7).withValues(alpha: 0.3),
                          border: Border(bottom: BorderSide(color: const Color(0xFF6C5CE7).withValues(alpha: 0.5))),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.touch_app_rounded, color: Color(0xFF00CEC9), size: 18),
                            SizedBox(width: 8),
                            Text(
                              "اضغط هنا لإظهار الشريط العلوي والقائمة الرئيسية ⬇️",
                              style: TextStyle(
                                color: Color(0xFF00CEC9),
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),

            // Active Screen Body (Item 1: Fully Responsive Container)
            Expanded(
              child: currentNavItem != null
                  ? currentNavItem.screen
                  : const Center(
                      child: Text(
                        "لا تملك صلاحيات لعرض هذا القسم",
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  },
),
);
}
}

class _NavItem {
  final String label;
  final IconData icon;
  final Widget screen;

  _NavItem({
    required this.label,
    required this.icon,
    required this.screen,
  });
}
