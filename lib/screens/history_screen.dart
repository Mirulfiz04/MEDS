import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/data_export_service.dart';
import '../models/session_summary.dart';
import '../services/session_repository.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/tab_top_bar.dart';
import '../viewmodels/history_view_model.dart';
import '../widgets/app_nav_drawer.dart';
import '../widgets/email_export_sheet.dart';
import '../widgets/history_filter_sheet.dart';
import '../widgets/history_summary_card.dart';
import '../widgets/session_history_card.dart';
import '../widgets/page_column.dart';
import '../widgets/ui_kit.dart';
import 'notifications_screen.dart';
import 'session_details_page.dart';
import 'session_readiness_screen.dart';
import '../widgets/meds_loader.dart';

const Color _accent = MedsColors.accent;

/// The Session History tab. Thin UI over [HistoryViewModel] — all data,
/// filtering and search live in the view model + repository.
class HistoryScreen extends StatefulWidget {
  final List<CameraDescription> cameras;
  final ValueChanged<int> onOpenTab;
  final SessionRepository? repository;

  /// Deletes a session for real (tests pass a fake).
  final Future<bool> Function(String sessionId)? deleter;

  const HistoryScreen({
    super.key,
    required this.cameras,
    required this.onOpenTab,
    this.repository,
    this.deleter,
  });

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen>
    with WidgetsBindingObserver {
  late final _vm = HistoryViewModel(
    repository: widget.repository ?? SupabaseSessionRepository(),
    deleter: widget.deleter ?? SupabaseService().deleteSessionAndReadings,
  );
  final _auth = AuthService();
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  String? _name;
  String? _avatarUrl;

  // Multi-select bulk export.
  bool _selecting = false;
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _vm.onDeleteFailed = _snack;
    _vm.load();
    _loadProfile();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // A delete the user saw confirmed must not be lost: do it now.
    _vm.flushPending();
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    _vm.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Going to the background may end in the app being closed.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _vm.flushPending();
      ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _swipeDelete(SessionSummary s) {
    _vm.scheduleDelete(s.sessionId);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text('Session deleted'),
        duration: _vm.undoWindow,
        action: SnackBarAction(
            label: 'Undo', onPressed: () => _vm.undoDelete(s.sessionId)),
      ));
  }

  Widget _swipeable(SessionSummary s) => Dismissible(
        key: ValueKey('swipe-${s.sessionId}'),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => _swipeDelete(s),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
              color: MedsColors.red, borderRadius: BorderRadius.circular(20)),
          child: const Icon(Icons.delete_outline, color: Colors.white),
        ),
        child: _card(s),
      );

  Future<void> _loadProfile() async {
    try {
      final p = await _auth.loadProfile();
      if (mounted) {
        setState(() {
          _name = p.name?.isNotEmpty == true ? p.name : p.email;
          _avatarUrl = p.avatarUrl;
        });
      }
    } catch (_) {}
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 240) {
      _vm.loadMore();
    }
  }

  // --- Multi-select --------------------------------------------------------

  void _enterSelection(String firstId) {
    setState(() {
      _selecting = true;
      _selected
        ..clear()
        ..add(firstId);
    });
  }

  void _exitSelection() {
    setState(() {
      _selecting = false;
      _selected.clear();
    });
  }

  void _toggleSelection(String id) {
    setState(() {
      if (!_selected.add(id)) _selected.remove(id);
      if (_selected.isEmpty) _selecting = false;
    });
  }

  void _selectAllVisible() {
    setState(() {
      _selected.addAll(_vm.visible.map((s) => s.sessionId));
    });
  }

  Future<void> _exportSelected() async {
    if (_selected.isEmpty) return;
    final ids = Set<String>.from(_selected);
    final myEmail = _auth.currentUser?.email;
    final sent = await showEmailExportSheet(
      context,
      title: 'Export ${ids.length} session${ids.length == 1 ? '' : 's'}',
      subject: 'MEDS — ${ids.length} session${ids.length == 1 ? '' : 's'}',
      myEmail: myEmail,
      historyScope: 'multi',
      builder: ({required bool includeCsv, required bool includePdf}) =>
          DataExportService().loadSelectedExport(
        sessionIds: ids,
        includeCsv: includeCsv,
        includePdf: includePdf,
      ),
    );
    if (sent && mounted) _exitSelection();
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
    );
    if (range != null) {
      _vm.setDateFilter(DateFilter.custom, start: range.start, end: range.end);
    }
  }

  Future<void> _openFilters() async {
    final result = await showHistoryFilterSheet(context, _vm.filters);
    if (result != null) _vm.setFilters(result);
  }

  void _openSummary(String sessionId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SessionDetailsPage(sessionId: sessionId),
      ),
    );
  }

  Future<void> _startSession() async {
    final ran = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SessionReadinessScreen(
          cameras: widget.cameras,
          onOpenTab: widget.onOpenTab,
        ),
      ),
    );
    if (ran == true) _vm.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && mounted) _exitSelection();
      },
      child: Scaffold(
      key: _scaffoldKey,
      drawer: AppNavDrawer(
        name: _name,
        avatarUrl: _avatarUrl,
        onOpenTab: widget.onOpenTab,
        onNotifications: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const NotificationsScreen())),
        onSignOut: _auth.signOut,
      ),
      body: SafeArea(
        child: _list(),
      ),
      ),
    );
  }

  Widget _list() {
    return ListenableBuilder(
          listenable: _vm,
          builder: (context, _) {
            return Column(
              children: [
                _selecting ? _selectionHeader() : _header(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      if (!_selecting) ...[
                        _filterChips(),
                        const SizedBox(height: 12),
                        _searchBar(),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _vm.refresh,
                    color: _accent,
                    child: _content(),
                  ),
                ),
                if (_selecting) _selectionBar(),
              ],
            );
          },
        );
  }

  Widget _header() {
    return TabTopBar(
      title: 'History',
      subtitle: 'Your past sessions',
      actions: [
        IconButton(
          icon: const Icon(Icons.checklist_rounded, color: _accent),
          tooltip: 'Select & export',
          onPressed: _vm.hasAnySessions
              ? () => setState(() {
                    _selecting = true;
                    _selected.clear();
                  })
              : null,
        ),
      ],
    );
  }

  Widget _selectionHeader() {
    return TabTopBar(
      title: '${_selected.length} selected',
      leading: IconButton(
        icon: const Icon(Icons.close, color: _accent),
        tooltip: 'Cancel',
        onPressed: _exitSelection,
      ),
      trailing: TextButton.icon(
        onPressed: _selectAllVisible,
        icon: const Icon(Icons.done_all, size: 18),
        label: const Text('Select all'),
        style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.primary),
      ),
    );
  }

  Widget _selectionBar() {
    final n = _selected.length;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  n == 0 ? 'Tap sessions to select them' : '$n selected',
                  style: TextStyle(
                    color: n == 0 ? MedsColors.mutedOf(context) : null,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: n == 0 ? null : _exportSelected,
                style: FilledButton.styleFrom(
                    backgroundColor: MedsColors.greenDark),
                icon: const Icon(Icons.mark_email_read_outlined),
                label: Text('Export${n == 0 ? '' : ' ($n)'}'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterChips() {
    const labels = {
      DateFilter.today: 'Today',
      DateFilter.week: 'This Week',
      DateFilter.month: 'This Month',
      DateFilter.custom: 'Custom',
    };
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: labels.entries.map((e) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _chip(
                    label: e.value,
                    selected: _vm.dateFilter == e.key,
                    onTap: () {
                      if (e.key == DateFilter.custom) {
                        _pickCustomRange();
                      } else {
                        _vm.setDateFilter(e.key);
                      }
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _FilterButton(
          activeCount: _vm.filters.activeCount,
          onTap: _openFilters,
        ),
      ],
    );
  }

  Widget _chip(
      {required String label,
      required bool selected,
      required VoidCallback onTap}) {
    return Material(
      color: selected ? _accent : Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: selected
                ? null
                : Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : MedsColors.mutedOf(context),
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _searchBar() {
    return TextField(
      controller: _searchCtrl,
      onChanged: _vm.setSearch,
      decoration: InputDecoration(
        hintText: 'Search session or date',
        prefixIcon: Icon(Icons.search, color: MedsColors.mutedOf(context)),
        suffixIcon: _searchCtrl.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close, size: 18),
                onPressed: () {
                  _searchCtrl.clear();
                  _vm.setSearch('');
                },
              ),
      ),
    );
  }

  Widget _content() {
    if (_vm.loading && !_vm.hasAnySessions) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(
            height: 320,
            child: Center(child: MedsLoader(color: _accent)),
          ),
        ],
      );
    }

    if (_vm.error != null) {
      return _stateScroll(
        EmptyState(
          icon: Icons.cloud_off,
          title: 'Session history could not be loaded.',
          message: 'Please check your connection and try again.',
          color: MedsColors.red,
          action: FilledButton.icon(
            onPressed: _vm.refresh,
            style: FilledButton.styleFrom(backgroundColor: _accent),
            icon: const Icon(Icons.refresh),
            label: const Text('Try Again'),
          ),
        ),
      );
    }

    if (!_vm.hasAnySessions) {
      return _stateScroll(
        EmptyState(
          icon: Icons.event_busy,
          title: 'No monitoring sessions found',
          message:
              'Complete your first monitoring session to view your emotional '
              'history here.',
          color: MedsColors.purple,
          action: FilledButton.icon(
            onPressed: _startSession,
            style: FilledButton.styleFrom(backgroundColor: _accent),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Start New Session'),
          ),
        ),
      );
    }

    final items = _vm.visible;
    if (items.isEmpty) {
      if (!_vm.canClearFilters) {
        // Only the date range hides them, which "Clear filters" would not change.
        return _stateScroll(
          EmptyState(
            icon: Icons.event_busy,
            title: _vm.dateFilter == DateFilter.today
                ? 'No sessions today'
                : 'No sessions in this period',
            message: 'Pick another date range above to see older sessions.',
            color: MedsColors.blue,
          ),
        );
      }
      return _stateScroll(
        EmptyState(
          icon: Icons.filter_alt_off,
          title: 'No sessions match the selected filters.',
          message: 'Try a different date range or clear your filters.',
          color: MedsColors.blue,
          action: OutlinedButton.icon(
            onPressed: () {
              _searchCtrl.clear();
              _vm.clearFilters();
            },
            icon: const Icon(Icons.filter_alt_off),
            label: const Text('Clear filters'),
          ),
        ),
      );
    }

    var perRow = 1;
    if (DesktopShell.of(context)) {
      perRow = 2;
      // More rows fit on screen, so the first page may not fill it, and a list
      // that can't scroll would never ask for the next one.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollCtrl.hasClients) _onScroll();
      });
    }
    return LayoutBuilder(builder: (context, constraints) {
      if (perRow > 1 && constraints.maxWidth >= 1100) perRow = 3;
      final rows = (items.length / perRow).ceil();
      return _rows(items, perRow, rows);
    });
  }

  Widget _card(SessionSummary s) => SessionHistoryCard(
        session: s,
        onViewSummary: () => _openSummary(s.sessionId),
        selectionMode: _selecting,
        selected: _selected.contains(s.sessionId),
        onSelectToggle: () => _toggleSelection(s.sessionId),
        onLongPress: () => _enterSelection(s.sessionId),
      );

  Widget _rows(List<SessionSummary> items, int perRow, int rows) {
    return ListView.builder(
      controller: _scrollCtrl,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      itemCount: rows + 2, // summary header + rows + footer
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: HistorySummaryCard(summary: _vm.summary),
          );
        }
        if (i == rows + 1) {
          return _vm.hasMore
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                      child: SizedBox(
                          height: 22,
                          width: 22,
                          child: MedsLoader(
                              strokeWidth: 2, color: _accent))),
                )
              : const SizedBox(height: 8);
        }
        if (perRow == 1) {
          final s = items[i - 1];
          return _selecting || DesktopShell.of(context) ? _card(s) : _swipeable(s);
        }
        final first = (i - 1) * perRow;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var j = first; j < first + perRow; j++) ...[
              if (j > first) const SizedBox(width: 12),
              Expanded(
                  child: j < items.length ? _card(items[j]) : const SizedBox()),
            ],
          ],
        );
      },
    );
  }

  Widget _stateScroll(Widget child) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [SizedBox(height: 360, child: child)],
    );
  }
}

class _FilterButton extends StatelessWidget {
  final int activeCount;
  final VoidCallback onTap;
  const _FilterButton({required this.activeCount, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: IconButton(
            icon: const Icon(Icons.tune, color: _accent),
            tooltip: 'More filters',
            onPressed: onTap,
          ),
        ),
        if (activeCount > 0)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              width: 18,
              height: 18,
              decoration: const BoxDecoration(
                  color: MedsColors.red, shape: BoxShape.circle),
              child: Center(
                child: Text('$activeCount',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold)),
              ),
            ),
          ),
      ],
    );
  }
}
