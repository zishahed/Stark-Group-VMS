import 'dart:math' as math;
import 'dart:async';

import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'main.dart';
import 'screens.dart' show VehicleFormDialog;
import 'dashboard_summary.dart';
import 'maintenance.dart';
import 'drivers.dart';
import 'vehicle_documents.dart';

const _pine = Color(0xFF1C3027);
const _muted = Color(0xFF647368);
const _border = Color(0xFFE4E9E2);
const _panel = Color(0xFFF1F2EE);
const _amber = Color(0xFFE4A62A);
const _pageSize = 9;
const _colCheck = 42.0;
const _colGap = 8.0;
const _colStatus = 60.0;

const _flexVehicle = 22;
const _flexBrand = 14;
const _flexType = 12;
const _flexPlate = 26;
const _flexDepot = 18;

/// Desktop-first dashboard. Uses the existing authenticated API and retains
/// the existing VehicleFormDialog for adding/editing vehicle records.
class FleetDashboardScreen extends StatefulWidget {
  final ApiClient api;
  final AuthSession session;
  final VoidCallback onLogout;
  const FleetDashboardScreen({
    super.key,
    required this.api,
    required this.session,
    required this.onLogout,
  });
  @override
  State<FleetDashboardScreen> createState() => _FleetDashboardScreenState();
}

class _FleetDashboardScreenState extends State<FleetDashboardScreen> {
  final _search = TextEditingController();
  final _notificationKey = GlobalKey<_NotificationsCardState>();

  void _notify(String message, {bool isError = false}) {
    _notificationKey.currentState?.addNotification(message, isError: isError);
  }

  final Set<String> _selectedIds = <String>{};
  VehiclePage? _listing;
  FleetSummary? _summary;
  List<VehicleDocumentAlert> _alerts = const [];
  Vehicle? _drawerVehicle;
  bool _drawerOpen = false;
  bool _notificationsInDrawer = false;
  bool _maintenanceModule = false;
  bool _driversModule = false;
  bool _dashboardModule = false;
  DriverRegistryFilters _driverFilters = const DriverRegistryFilters();
  MaintenanceRegistryFilters _maintenanceFilters =
      const MaintenanceRegistryFilters();
  bool _loading = true;
  bool _alertsLoading = true;
  bool _archiving = false;
  String _appliedSearch = '';
  String? _statusFilter;
  String? _vehicleTypeFilter;
  String? _fuelTypeFilter;
  String? _assignmentStatusFilter;
  String _sortBy = 'createdAt';
  String _sortDirection = 'desc';
  int _currentPage = 0;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _loadGeneration++;
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload({int? page}) async {
    final requestedPage = page ?? _currentPage;
    final generation = ++_loadGeneration;
    setState(() {
      _currentPage = requestedPage;
      _loading = true;
      _alertsLoading = true;
      _selectedIds.clear();
      _drawerOpen = false;
      _notificationsInDrawer = false;
    });
    unawaited(_reloadAlerts(generation));
    try {
      // The summary is fleet-wide, not derived from the visible vehicles.
      final results = await Future.wait<Object>([
        widget.api.listVehicles(
          page: requestedPage,
          size: _pageSize,
          search: _appliedSearch,
          status: _statusFilter,
          vehicleType: _vehicleTypeFilter,
          fuelType: _fuelTypeFilter,
          assignmentStatus: _assignmentStatusFilter,
          sortBy: _sortBy,
          direction: _sortDirection,
        ),
        widget.api.getFleetSummary(),
      ]);
      if (!mounted || generation != _loadGeneration) return;
      final vehicles = results[0] as VehiclePage;
      final summary = results[1] as FleetSummary;
      if (requestedPage > 0 &&
          vehicles.items.isEmpty &&
          requestedPage >= vehicles.totalPages) {
        // Deleting the last vehicle on a page should not strand the user.
        await _reload(page: math.max(0, vehicles.totalPages - 1));
        return;
      }
      setState(() {
        _listing = vehicles;
        _summary = summary;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() => _loading = false);
      _notify('Unable to load vehicles: $error', isError: true);
    }
  }

  Future<void> _reloadAlerts(int generation) async {
    try {
      final alerts = await widget.api.getVehicleDocumentAlerts();
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _alerts = alerts;
        _alertsLoading = false;
      });
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() => _alertsLoading = false);
      _notify('Unable to load document alerts: $error', isError: true);
    }
  }

  void _applySearch() {
    _appliedSearch = _search.text.trim();
    _reload(page: 0);
  }

  void _applyRegistryFilters({
    String? status,
    String? vehicleType,
    String? fuelType,
    String? assignmentStatus,
    required String sortBy,
    required String direction,
  }) {
    setState(() {
      _statusFilter = status;
      _vehicleTypeFilter = vehicleType;
      _fuelTypeFilter = fuelType;
      _assignmentStatusFilter = assignmentStatus;
      _sortBy = sortBy;
      _sortDirection = direction;
    });
    _reload(page: 0);
  }

  void _openVehicle(Vehicle vehicle) {
    setState(() {
      _drawerVehicle = vehicle;
      _drawerOpen = true;
      _notificationsInDrawer = false;
      _maintenanceModule = false;
      _driversModule = false;
      _dashboardModule = false;
    });
  }

  void _openMaintenanceModule() {
    setState(() {
      _maintenanceModule = true;
      _driversModule = false;
      _dashboardModule = false;
      _drawerOpen = false;
      _notificationsInDrawer = false;
      _drawerVehicle = null;
    });
  }

  void _openDriversModule() {
    setState(() {
      _driversModule = true;
      _maintenanceModule = false;
      _dashboardModule = false;
      _drawerOpen = false;
      _notificationsInDrawer = false;
      _drawerVehicle = null;
    });
  }

  void _openDashboardModule() {
    setState(() {
      _dashboardModule = true;
      _maintenanceModule = false;
      _driversModule = false;
      _drawerOpen = false;
      _notificationsInDrawer = false;
      _drawerVehicle = null;
    });
  }

  void _openVehicleRegistry() {
    setState(() {
      _maintenanceModule = false;
      _driversModule = false;
      _dashboardModule = false;
      _drawerOpen = false;
      _notificationsInDrawer = false;
    });
  }

  void _closeVehicle() {
    setState(() {
      _drawerOpen = false;
      _notificationsInDrawer = false;
    });
  }

  Future<void> _refreshMaintenanceState() async {
    final selectedId = _drawerVehicle?.id;
    try {
      final summaryFuture = widget.api.getFleetSummary();
      final vehicleFuture = selectedId == null
          ? null
          : widget.api.getVehicle(selectedId);
      final summary = await summaryFuture;
      final vehicle = vehicleFuture == null ? null : await vehicleFuture;
      if (!mounted) return;
      setState(() {
        _summary = summary;
        if (vehicle != null && _drawerVehicle?.id == selectedId) {
          _drawerVehicle = vehicle;
          final listing = _listing;
          if (listing != null) {
            _listing = VehiclePage(
              listing.items
                  .map((item) => item.id == vehicle.id ? vehicle : item)
                  .toList(),
              listing.total,
              listing.page,
              listing.size,
              listing.totalPages,
            );
          }
        }
      });
    } catch (error) {
      if (mounted) {
        _notify(
          'Unable to refresh fleet maintenance status: $error',
          isError: true,
        );
      }
    }
  }

  void _toggleNotifications() {
    setState(() {
      final isOpen = _drawerOpen && _notificationsInDrawer;
      _drawerOpen = !isOpen;
      _notificationsInDrawer = !isOpen;
      if (!isOpen) {
        _drawerVehicle = null;
        _maintenanceModule = false;
        _driversModule = false;
        _dashboardModule = false;
      }
    });
  }

  Widget _drawerContent() {
    if (_notificationsInDrawer) {
      return _VehicleDocumentAlertsDrawer(
        key: const ValueKey('vehicle-document-alerts'),
        alerts: _alerts,
        loading: _alertsLoading,
        onClose: _closeVehicle,
      );
    }

    final vehicle = _drawerVehicle;
    if (vehicle == null) {
      return const _EmptyVehicleDetailsDrawer(key: ValueKey('blank-workspace'));
    }

    return _VehicleDetailsDrawer(
      key: ValueKey(vehicle.id),
      api: widget.api,
      vehicle: vehicle,
      onClose: _closeVehicle,
      onEdit: _archiving ? null : () => _editVehicle(vehicle),
      onArchive: _archiving ? null : () => _archive([vehicle]),
      onMaintenanceChanged: _refreshMaintenanceState,
    );
  }

  Widget _animatedDrawerContent() {
    return ClipRect(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: _drawerOpen
            ? TweenAnimationBuilder<double>(
                key: const ValueKey('open-drawer'),
                tween: Tween(begin: 1, end: 0),
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutCubic,
                builder: (context, progress, child) => Transform.translate(
                  offset: Offset(-progress * 38, 0),
                  child: Opacity(opacity: 1 - progress, child: child),
                ),
                child: _drawerContent(),
              )
            : _drawerContent(),
      ),
    );
  }

  void _toggleSelection(String id, bool selected) {
    setState(() {
      if (selected) {
        _selectedIds.add(id);
      } else {
        _selectedIds.remove(id);
      }
    });
  }

  void _toggleAll(bool? selected) {
    setState(() {
      final ids = (_listing?.items ?? <Vehicle>[])
          .take(_pageSize)
          .map((v) => v.id);
      if (selected == true) {
        _selectedIds.addAll(ids);
      } else {
        _selectedIds.removeAll(ids);
      }
    });
  }

  Future<void> _editVehicle([Vehicle? vehicle]) async {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => VehicleFormDialog(
        api: widget.api,
        vehicle: vehicle,
        onError: (error) =>
            _notify('Unable to save vehicle: $error', isError: true),
      ),
    );
    if (changed == true && mounted) {
      await _reload(page: vehicle == null ? 0 : _currentPage);
      if (mounted) {
        _notify(
          vehicle == null
              ? 'Vehicle successfully registered.'
              : 'Vehicle successfully edited.',
        );
      }
    }
  }

  Future<bool> _confirmArchive(List<Vehicle> vehicles) async {
    final many = vehicles.length > 1;
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: Text(
              many
                  ? 'Delete ${vehicles.length} selected vehicles?'
                  : 'Delete ${vehicles.first.vehicleName}?',
            ),
            content: const Text(
              'Are you sure you want to delete this vehicle from the list? ',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                icon: const Icon(Icons.delete_outlined),
                label: Text(many ? 'Deletion selected' : 'Delete vehicle'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _archive(List<Vehicle> vehicles) async {
    if (vehicles.isEmpty || _archiving) return;
    if (!await _confirmArchive(vehicles) || !mounted) return;
    setState(() => _archiving = true);
    var archived = 0;
    final failures = <String>[];
    for (final vehicle in vehicles) {
      try {
        // Existing DELETE is ownership-protected and performs soft deletion.
        await widget.api.deleteVehicle(vehicle.id);
        archived++;
      } catch (_) {
        failures.add(vehicle.numberPlate);
      }
    }
    if (!mounted) return;
    setState(() => _archiving = false);
    await _reload(page: _currentPage);
    if (!mounted) return;
    if (archived > 0) {
      _notify(
        archived == 1
            ? 'Vehicle successfully deleted.'
            : '$archived vehicles successfully deleted.',
      );
    }
    if (failures.isNotEmpty) {
      _notify(
        '${failures.length} deletion(s) failed: ${failures.join(', ')}',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _listing?.items ?? <Vehicle>[];
    return Scaffold(
      backgroundColor: ivory,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final outer = constraints.maxWidth >= 1200 ? 18.0 : 12.0;
            final layoutWidth = math.max(0.0, constraints.maxWidth - outer * 2);
            final sidebarWidth = (layoutWidth * 0.19).clamp(205.0, 270.0);
            final gutter = layoutWidth >= 1150 ? 20.0 : 12.0;
            final showWorkArea = layoutWidth >= 1080;
            final workWidth = showWorkArea
                ? (layoutWidth * 0.28).clamp(330.0, 430.0)
                : 0.0;
            return Center(
              child: SizedBox(
                width: layoutWidth,
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: sidebarWidth,
                          child: _ProfileSignOutBar(
                            user: widget.session,
                            onLogout: widget.onLogout,
                          ),
                        ),
                        SizedBox(width: gutter),
                        Expanded(
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.only(bottom: 4),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: _pine.withValues(alpha: .65),
                                    width: 1.5,
                                  ),
                                ),
                              ),
                              child: Text(
                                'Stark Group Limited',
                                style: GoogleFonts.greatVibes(
                                  color: _pine,
                                  fontSize: 42,
                                  height: 1.15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: gutter),
                        SizedBox(
                          width: showWorkArea ? workWidth : 324,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _NotificationsCard(
                              key: _notificationKey,
                              alertCount: _alerts.length,
                              selected: _drawerOpen && _notificationsInDrawer,
                              maintenanceSelected: _maintenanceModule,
                              driversSelected: _driversModule,
                              dashboardSelected: _dashboardModule,
                              onRegistryTap: _openVehicleRegistry,
                              onMaintenanceTap: _openMaintenanceModule,
                              onDriversTap: _openDriversModule,
                              onDashboardTap: _openDashboardModule,
                              onNotificationsTap: _toggleNotifications,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: Stack(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                width: sidebarWidth,
                                child: LayoutBuilder(
                                  builder: (context, sidebarConstraints) {
                                    final comingSoonHeight = math.max(
                                      180.0,
                                      sidebarConstraints.maxHeight - 330,
                                    );
                                    return SingleChildScrollView(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          _DashboardSidebar(
                                            summary: _summary,
                                            loading:
                                                _loading && _summary == null,
                                          ),
                                          if (_driversModule) ...[
                                            const SizedBox(height: 14),
                                            DriverRegistryFilterPanel(
                                              filters: _driverFilters,
                                              onChanged: (filters) => setState(
                                                () => _driverFilters = filters,
                                              ),
                                            ),
                                          ] else if (_maintenanceModule) ...[
                                            const SizedBox(height: 14),
                                            MaintenanceRegistryFilterPanel(
                                              filters: _maintenanceFilters,
                                              onChanged: (filters) => setState(
                                                () => _maintenanceFilters =
                                                    filters,
                                              ),
                                            ),
                                          ] else if (!_dashboardModule) ...[
                                            const SizedBox(height: 14),
                                            SizedBox(
                                              height: comingSoonHeight,
                                              child: _ComingSoonCard(
                                                loading: _loading,
                                                onApply: _applyRegistryFilters,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                              SizedBox(width: gutter),
                              Expanded(
                                child: _dashboardModule
                                    ? DashboardSummaryScreen(api: widget.api)
                                    : _maintenanceModule
                                    ? MaintenanceModuleScreen(
                                        api: widget.api,
                                        onChanged: _refreshMaintenanceState,
                                        filters: _maintenanceFilters,
                                      )
                                    : _driversModule
                                    ? DriversRegistryScreen(
                                        api: widget.api,
                                        onChanged: _refreshMaintenanceState,
                                        filters: _driverFilters,
                                      )
                                    : _mainContent(items, layoutWidth),
                              ),
                              if (showWorkArea &&
                                  !_maintenanceModule &&
                                  !_driversModule &&
                                  !_dashboardModule) ...[
                                SizedBox(width: gutter),
                                SizedBox(
                                  width: workWidth,
                                  child: _animatedDrawerContent(),
                                ),
                              ],
                            ],
                          ),
                          if (!showWorkArea &&
                              !_maintenanceModule &&
                              !_driversModule &&
                              !_dashboardModule &&
                              _drawerOpen)
                            Positioned(
                              top: 0,
                              right: 0,
                              bottom: 0,
                              width: math.min(400.0, layoutWidth * .92),
                              child: Material(
                                color: Colors.transparent,
                                elevation: 18,
                                shadowColor: _pine.withValues(alpha: .18),
                                child: _animatedDrawerContent(),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: _DashboardFooter(),
                    ),
                    const SizedBox(height: 6),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _mainContent(List<Vehicle> items, double viewportWidth) {
    final narrow = viewportWidth < 1170;
    final pageItems = items.take(_pageSize).toList();
    final selectedOnPage = pageItems
        .where((v) => _selectedIds.contains(v.id))
        .toList();
    final allSelected =
        pageItems.isNotEmpty && selectedOnPage.length == pageItems.length;
    final partiallySelected = selectedOnPage.isNotEmpty && !allSelected;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: narrow ? 4 : 8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _border),
          boxShadow: [
            BoxShadow(
              color: _pine.withValues(alpha: .045),
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        padding: EdgeInsets.all(narrow ? 12 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Vehicle registry',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 19,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Select a vehicle to open its full details.',
                        style: GoogleFonts.spaceGrotesk(
                          color: _muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: _archiving ? null : () => _editVehicle(),
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Register vehicle'),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _loading || _archiving ? null : () => _reload(),
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: 'Refresh vehicles',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    onSubmitted: (_) => _applySearch(),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search name, number plate, or depot',
                      isDense: true,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        tooltip: 'Apply search',
                        onPressed: _applySearch,
                        icon: const Icon(Icons.arrow_forward_rounded),
                      ),
                    ),
                  ),
                ),
                if (selectedOnPage.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: _archiving || _loading
                        ? null
                        : () => _archive(selectedOnPage),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                    ),
                    icon: _archiving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.delete_sweep_outlined, size: 18),
                    label: Text('Delete (${selectedOnPage.length})'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            _RegistryHead(
              checked: allSelected,
              partlyChecked: partiallySelected,
              onSelectAll: _loading || pageItems.isEmpty || _archiving
                  ? null
                  : (_) => _toggleAll(!allSelected),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context)
                    .copyWith(scrollbars: false),
                child: _loading
                    ? const SingleChildScrollView(child: _RegistrySkeleton())
                    : pageItems.isEmpty
                    ? const Center(child: _EmptyRegistry())
                    : SingleChildScrollView(
                        child: Column(
                          children: [
                            ...pageItems.map(
                              (vehicle) => Padding(
                                key: ValueKey(vehicle.id),
                                padding: const EdgeInsets.only(bottom: 7),
                                child: _VehicleListRow(
                                  vehicle: vehicle,
                                  checked: _selectedIds.contains(vehicle.id),
                                  highlighted:
                                      _drawerOpen &&
                                      _drawerVehicle?.id == vehicle.id,
                                  onChecked: (checked) =>
                                      _toggleSelection(vehicle.id, checked),
                                  onTap: () => _openVehicle(vehicle),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            _Pagination(
              page: _currentPage,
              totalPages: _listing?.totalPages ?? 0,
              totalCount: _listing?.total ?? 0,
              visibleCount: pageItems.length,
              disabled: _loading || _archiving,
              onPage: (page) => _reload(page: page),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComingSoonCard extends StatefulWidget {
  final bool loading;
  final void Function({
    String? status,
    String? vehicleType,
    String? fuelType,
    String? assignmentStatus,
    required String sortBy,
    required String direction,
  })
  onApply;

  const _ComingSoonCard({required this.loading, required this.onApply});

  @override
  State<_ComingSoonCard> createState() => _ComingSoonCardState();
}

class _ComingSoonCardState extends State<_ComingSoonCard> {
  String _status = '';
  String _vehicleType = '';
  String _fuelType = '';
  String _assignmentStatus = '';
  String _sortBy = 'createdAt';
  String _direction = 'desc';
  Timer? _applyTimer;

  static const _sortOptions = {
    'vehicleName': 'Vehicle name',
    'numberPlate': 'Number plate',
    'manufacturer': 'Manufacturer',
    'manufactureYear': 'Manufacture year',
    'createdAt': 'Date added',
    'updatedAt': 'Last updated',
  };

  void _updateAndScheduleApply(VoidCallback update) {
    setState(update);
    _applyTimer?.cancel();
    _applyTimer = Timer(const Duration(milliseconds: 350), () {
      _applyTimer = null;
      if (mounted) _apply();
    });
  }

  void _apply() {
    _applyTimer?.cancel();
    _applyTimer = null;
    widget.onApply(
      status: _status.isEmpty ? null : _status,
      vehicleType: _vehicleType.isEmpty ? null : _vehicleType,
      fuelType: _fuelType.isEmpty ? null : _fuelType,
      assignmentStatus: _assignmentStatus.isEmpty ? null : _assignmentStatus,
      sortBy: _sortBy,
      direction: _direction,
    );
  }

  void _clear() {
    _applyTimer?.cancel();
    _applyTimer = null;
    setState(() {
      _status = '';
      _vehicleType = '';
      _fuelType = '';
      _assignmentStatus = '';
      _sortBy = 'createdAt';
      _direction = 'desc';
    });
    widget.onApply(sortBy: 'createdAt', direction: 'desc');
  }

  @override
  void dispose() {
    _applyTimer?.cancel();
    super.dispose();
  }

  Widget _dropdown({
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 11,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: _pine, width: 1.2),
        ),
      ),
      style: const TextStyle(color: _pine, fontSize: 12),
      items: items,
      onChanged: widget.loading ? null : onChanged,
    );
  }

  Widget _statusOption({
    required String label,
    required String value,
    required Color dotColor,
  }) {
    final selected = _status == value;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 4, bottom: 4),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: widget.loading
                ? null
                : () => _updateAndScheduleApply(() => _status = value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              constraints: const BoxConstraints(minHeight: 36),
              padding: const EdgeInsets.symmetric(horizontal: 7),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFFE4F0E9) : Colors.white,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: selected ? const Color(0xFFB7D3C2) : _border,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? _pine : const Color(0xFF414841),
                        fontSize: 10.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _border),
      ),
      padding: const EdgeInsets.all(15),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE4F0E9),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.tune_rounded, color: _pine, size: 19),
                ),
                const SizedBox(width: 9),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Filters',
                        style: TextStyle(
                          color: _pine,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Refine your vehicle list',
                        style: TextStyle(color: _muted, fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: widget.loading ? null : _clear,
                  tooltip: 'Reset filters',
                  style: IconButton.styleFrom(
                    foregroundColor: _pine,
                    backgroundColor: Colors.white,
                    hoverColor: forest.withValues(alpha: .10),
                    fixedSize: const Size.square(36),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: const BorderSide(color: _border),
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(height: 1, color: _border),
            const SizedBox(height: 13),
            Row(
              children: [
                _statusOption(
                  label: 'All vehicles',
                  value: '',
                  dotColor: const Color(0xFF8DA8BC),
                ),
                _statusOption(
                  label: 'Active',
                  value: 'ACTIVE',
                  dotColor: const Color(0xFF3B9A6C),
                ),
              ],
            ),
            Row(
              children: [
                _statusOption(
                  label: 'Maintenance',
                  value: 'MAINTENANCE',
                  dotColor: _amber,
                ),
                _statusOption(
                  label: 'Inactive',
                  value: 'INACTIVE',
                  dotColor: accent,
                ),
              ],
            ),
            const SizedBox(height: 5),
            _dropdown(
              value: _vehicleType,
              items: [
                const DropdownMenuItem(
                  value: '',
                  child: Text('All vehicle types'),
                ),
                for (final option in vehicleTypeOptions)
                  DropdownMenuItem(value: option, child: Text(_nice(option))),
              ],
              onChanged: (value) =>
                  _updateAndScheduleApply(() => _vehicleType = value ?? ''),
            ),
            const SizedBox(height: 9),
            _dropdown(
              value: _fuelType,
              items: [
                const DropdownMenuItem(
                  value: '',
                  child: Text('All fuel types'),
                ),
                for (final option in vehicleFuelTypeOptions)
                  DropdownMenuItem(value: option, child: Text(_nice(option))),
              ],
              onChanged: (value) =>
                  _updateAndScheduleApply(() => _fuelType = value ?? ''),
            ),
            const SizedBox(height: 9),
            _dropdown(
              value: _assignmentStatus,
              items: const [
                DropdownMenuItem(
                  value: '',
                  child: Text('All assignment statuses'),
                ),
                DropdownMenuItem(value: 'ASSIGNED', child: Text('Assigned')),
                DropdownMenuItem(
                  value: 'UNASSIGNED',
                  child: Text('Unassigned'),
                ),
              ],
              onChanged: (value) => _updateAndScheduleApply(
                () => _assignmentStatus = value ?? '',
              ),
            ),
            const SizedBox(height: 13),
            const Divider(height: 1, color: _border),
            const SizedBox(height: 13),
            Row(
              children: [
                Expanded(
                  child: _dropdown(
                    value: _sortBy,
                    items: [
                      for (final entry in _sortOptions.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                    ],
                    onChanged: (value) => _updateAndScheduleApply(
                      () => _sortBy = value ?? 'createdAt',
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                SizedBox(
                  width: 38,
                  height: 42,
                  child: OutlinedButton(
                    onPressed: widget.loading
                        ? null
                        : () {
                            _updateAndScheduleApply(() {
                              _direction = _direction == 'desc'
                                  ? 'asc'
                                  : 'desc';
                            });
                          },
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      side: const BorderSide(color: _border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    child: Icon(
                      _direction == 'desc'
                          ? Icons.arrow_downward_rounded
                          : Icons.arrow_upward_rounded,
                      color: _pine,
                      size: 19,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              _direction == 'desc' ? 'Descending order' : 'Ascending order',
              style: const TextStyle(color: _muted, fontSize: 10.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardFooter extends StatelessWidget {
  const _DashboardFooter();
  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: 10),
        SizedBox(
          width: 260,
          child: Divider(height: 1, thickness: 2, color: Color(0xFFD8DFD6)),
        ),
        SizedBox(height: 5),
        Text(
          'Vehicle management system v2.0.0',
          style: TextStyle(
            color: _pine,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'by ',
              style: TextStyle(
                color: _muted,
                fontSize: 11,
                fontWeight: FontWeight.w500,
                height: 1.2,
              ),
            ),
            _AuthorLink(
              label: 'Zunayed Iqbal Shahed',
              url: 'https://github.com/zishahed',
            ),
          ],
        ),
        SizedBox(height: 15),
      ],
    );
  }
}

class _AuthorLink extends StatefulWidget {
  final String label;
  final String url;
  const _AuthorLink({required this.label, required this.url});
  @override
  State<_AuthorLink> createState() => _AuthorLinkState();
}

class _AuthorLinkState extends State<_AuthorLink> {
  bool _hovered = false;
  Future<void> _openLink() async {
    final uri = Uri.parse(widget.url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.url,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: _openLink,
          child: Text(
            widget.label,
            style: TextStyle(
              color: _hovered ? _pine : forest,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              height: 1.2,
              decoration: _hovered
                  ? TextDecoration.underline
                  : TextDecoration.none,
              decorationColor: _pine,
            ),
          ),
        ),
      ),
    );
  }
}

class _SkeletonBox extends StatelessWidget {
  final double width;
  final double height;
  final double radius;
  const _SkeletonBox({
    required this.width,
    required this.height,
    this.radius = 8,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE7ECE7),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class _RegistrySkeleton extends StatelessWidget {
  const _RegistrySkeleton();
  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(_pageSize, (index) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFBF9),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: _border),
            ),
            child: const Row(
              children: [
                SizedBox(
                  width: _colCheck - 12,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _SkeletonBox(width: 18, height: 18, radius: 5),
                  ),
                ),
                Expanded(
                  flex: _flexVehicle,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _SkeletonBox(width: 110, height: 12),
                  ),
                ),
                SizedBox(width: _colGap),
                Expanded(
                  flex: _flexBrand,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _SkeletonBox(width: 70, height: 12),
                  ),
                ),
                SizedBox(width: _colGap),
                Expanded(
                  flex: _flexType,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _SkeletonBox(width: 55, height: 12),
                  ),
                ),
                SizedBox(width: _colGap),
                Expanded(
                  flex: _flexPlate,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _SkeletonBox(width: 140, height: 12),
                  ),
                ),
                SizedBox(width: _colGap),
                Expanded(
                  flex: _flexDepot,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _SkeletonBox(width: 90, height: 12),
                  ),
                ),
                SizedBox(width: _colGap),
                SizedBox(
                  width: _colStatus - 12,
                  child: Center(
                    child: _SkeletonBox(width: 12, height: 12, radius: 6),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class _DashboardSidebar extends StatelessWidget {
  final FleetSummary? summary;
  final bool loading;

  const _DashboardSidebar({required this.summary, required this.loading});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: const Color(0xFFE3E8E1)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'FLEET OVERVIEW',
            style: TextStyle(
              color: _muted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.3,
            ),
          ),
          const SizedBox(height: 14),
          _StatTile(
            'Total vehicles',
            summary?.total,
            Icons.directions_car_filled_rounded,
            const Color(0xFF4964A6),
          ),
          _StatTile(
            'Active',
            summary?.active,
            Icons.local_shipping_outlined,
            forest,
          ),
          _StatTile(
            'Maintenance',
            summary?.maintenance,
            Icons.handyman_outlined,
            _amber,
          ),
          _StatTile(
            'Inactive',
            summary?.inactive,
            Icons.cancel_outlined,
            accent,
          ),
          if (loading) ...[
            const SizedBox(height: 6),
            const LinearProgressIndicator(minHeight: 2),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _StatTile extends StatefulWidget {
  final String label;
  final int? count;
  final IconData icon;
  final Color color;
  const _StatTile(this.label, this.count, this.icon, this.color);
  @override
  State<_StatTile> createState() => _StatTileState();
}

class _StatTileState extends State<_StatTile> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        transform: Matrix4.translationValues(0, _hover ? -2 : 0, 0),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: _hover ? widget.color.withValues(alpha: .24) : _border,
          ),
          boxShadow: _hover
              ? [
                  BoxShadow(
                    color: widget.color.withValues(alpha: .09),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Icon(widget.icon, color: widget.color, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '${widget.count ?? '—'}',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
            ),
          ],
        ),
      ),
    );
  }
}

class _RegistryHead extends StatelessWidget {
  final bool checked, partlyChecked;
  final ValueChanged<bool?>? onSelectAll;
  const _RegistryHead({
    required this.checked,
    required this.partlyChecked,
    required this.onSelectAll,
  });
  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.poppins(
      color: _pine,
      fontSize: 14,
      fontWeight: FontWeight.bold,
      letterSpacing: .4,
    );
    return Row(
      children: [
        SizedBox(
          width: _colCheck,
          child: Tooltip(
            message: 'Select all vehicles on this page',
            child: Checkbox(
              value: partlyChecked ? null : checked,
              tristate: true,
              onChanged: onSelectAll,
              activeColor: forest,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        Expanded(
          flex: _flexVehicle,
          child: Text(
            'VEHICLE',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        const SizedBox(width: _colGap),
        Expanded(
          flex: _flexBrand,
          child: Text(
            'BRAND',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        const SizedBox(width: _colGap),
        Expanded(
          flex: _flexType,
          child: Text(
            'TYPE',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        const SizedBox(width: _colGap),
        Expanded(
          flex: _flexPlate,
          child: Text(
            'NUMBER PLATE',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        const SizedBox(width: _colGap),
        Expanded(
          flex: _flexDepot,
          child: Text(
            'DEPOT',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        const SizedBox(width: _colGap),
        SizedBox(
          width: _colStatus,
          child: Center(child: Text('STATUS', style: style)),
        ),
      ],
    );
  }
}

class _VehicleListRow extends StatefulWidget {
  final Vehicle vehicle;
  final bool checked, highlighted;
  final ValueChanged<bool> onChecked;
  final VoidCallback onTap;
  const _VehicleListRow({
    required this.vehicle,
    required this.checked,
    required this.highlighted,
    required this.onChecked,
    required this.onTap,
  });
  @override
  State<_VehicleListRow> createState() => _VehicleListRowState();
}

class _VehicleListRowState extends State<_VehicleListRow> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final emphasize = _hover || widget.highlighted;
    final vehicle = widget.vehicle;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 210),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, emphasize ? -2 : 0, 0),
        decoration: BoxDecoration(
          color: widget.highlighted
              ? const Color(0xFFE8F3EB)
              : emphasize
              ? const Color(0xFFFBFDFC)
              : ivory,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: widget.highlighted
                ? forest
                : emphasize
                ? const Color(0xFFBADAC5)
                : _border,
            width: widget.highlighted ? 1.7 : 1,
          ),
          boxShadow: emphasize
              ? [
                  BoxShadow(
                    color: forest.withValues(
                      alpha: widget.highlighted ? .16 : .11,
                    ),
                    blurRadius: 16,
                    offset: const Offset(0, 7),
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: widget.onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Row(
                children: [
                  SizedBox(
                    width: _colCheck,
                    child: Tooltip(
                      message: 'Select ${vehicle.vehicleName}',
                      child: Checkbox(
                        value: widget.checked,
                        onChanged: (checked) =>
                            widget.onChecked(checked ?? false),
                        activeColor: forest,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: _flexVehicle,
                    child: Text(
                      vehicle.vehicleName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: _colGap),
                  Expanded(
                    flex: _flexBrand,
                    child: Text(
                      vehicle.manufacturer,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _pine,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: _colGap),
                  Expanded(
                    flex: _flexType,
                    child: Text(
                      _nice(vehicle.vehicleType),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: _colGap),
                  Expanded(
                    flex: _flexPlate,
                    child: Text(
                      vehicle.numberPlate,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 11.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: _colGap),
                  Expanded(
                    flex: _flexDepot,
                    child: Text(
                      vehicle.assignedDepot,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted, fontSize: 11.5),
                    ),
                  ),
                  const SizedBox(width: _colGap),
                  SizedBox(
                    width: _colStatus,
                    child: Center(
                      child: Tooltip(
                        message: _nice(vehicle.status),
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: _statusDot(vehicle.status),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: _statusDot(vehicle.status)
                                    .withValues(alpha: .25),
                                blurRadius: 7,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Color _statusDot(String status) {
  return switch (status) {
    'INACTIVE' => accent,
    'MAINTENANCE' => _amber,
    _ => forest,
  };
}

String _nice(String value) {
  if (value.toUpperCase() == 'SUV') return 'SUV';
  return value
      .toLowerCase()
      .split('_')
      .map((piece) {
        if (piece.isEmpty) return piece;
        return '${piece[0].toUpperCase()}${piece.substring(1)}';
      })
      .join(' ');
}

class _EmptyRegistry extends StatelessWidget {
  const _EmptyRegistry();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 70),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.directions_car_outlined, size: 50, color: forest),
          SizedBox(height: 13),
          Text(
            'No vehicles found',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 5),
          Text(
            'Try another search or register a vehicle.',
            style: TextStyle(color: _muted, fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

class _Pagination extends StatelessWidget {
  final int page, totalPages, totalCount, visibleCount;
  final bool disabled;
  final ValueChanged<int> onPage;
  const _Pagination({
    required this.page,
    required this.totalPages,
    required this.totalCount,
    required this.visibleCount,
    required this.disabled,
    required this.onPage,
  });
  @override
  Widget build(BuildContext context) {
    final from = totalCount == 0 ? 0 : page * _pageSize + 1;
    final to = totalCount == 0 ? 0 : page * _pageSize + visibleCount;
    final numbered = <int>[];
    for (var i = 0; i < totalPages; i++) {
      if (i == 0 || i == totalPages - 1 || (i - page).abs() <= 1) {
        numbered.add(i);
      }
    }
    final controls = <Widget>[
      IconButton(
        tooltip: 'Previous page',
        onPressed: !disabled && page > 0 ? () => onPage(page - 1) : null,
        icon: const Icon(Icons.chevron_left_rounded),
      ),
    ];
    int? last;
    for (final number in numbered) {
      if (last != null && number > last + 1) {
        controls.add(
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 1),
            child: Text('…', style: TextStyle(color: _muted)),
          ),
        );
      }
      final active = number == page;
      controls.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: active
              ? FilledButton(
                  onPressed: disabled ? null : () => onPage(number),
                  style: FilledButton.styleFrom(
                    backgroundColor: forest,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(34, 34),
                    padding: EdgeInsets.zero,
                  ),
                  child: Text('${number + 1}'),
                )
              : OutlinedButton(
                  onPressed: disabled ? null : () => onPage(number),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _pine,
                    minimumSize: const Size(34, 34),
                    padding: EdgeInsets.zero,
                    side: const BorderSide(color: _border),
                  ),
                  child: Text('${number + 1}'),
                ),
        ),
      );
      last = number;
    }
    controls.add(
      IconButton(
        tooltip: 'Next page',
        onPressed: !disabled && page + 1 < totalPages
            ? () => onPage(page + 1)
            : null,
        icon: const Icon(Icons.chevron_right_rounded),
      ),
    );
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        spacing: 14,
        runSpacing: 10,
        children: [
          Text(
            'Showing $from–$to of $totalCount vehicles',
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
          Row(mainAxisSize: MainAxisSize.min, children: controls),
        ],
      ),
    );
  }
}

class _VehicleDocumentAlertsDrawer extends StatelessWidget {
  final List<VehicleDocumentAlert> alerts;
  final bool loading;
  final VoidCallback onClose;

  const _VehicleDocumentAlertsDrawer({
    super.key,
    required this.alerts,
    required this.loading,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: const Color(0xFFF0F6F1),
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Vehicle document alerts',
                    style: TextStyle(
                      color: _pine,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (alerts.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${alerts.length}',
                      style: const TextStyle(
                        color: accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                IconButton(
                  onPressed: onClose,
                  tooltip: 'Close notifications',
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Expanded(
            child: loading && alerts.isEmpty
                ? const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : alerts.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.notifications_none_rounded,
                            color: _muted,
                            size: 38,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'No vehicle document alerts.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    itemCount: alerts.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final alert = alerts[index];
                      final expired = alert.type == 'DOCUMENT_EXPIRED';
                      final missing = alert.type == 'DOCUMENT_MISSING';
                      final color = expired || missing
                          ? const Color(0xFFB3261E)
                          : const Color(0xFFB56B00);
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: .055),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: color.withValues(alpha: .16),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              expired
                                  ? Icons.error_outline_rounded
                                  : missing
                                  ? Icons.upload_file_outlined
                                  : Icons.schedule_outlined,
                              color: color,
                              size: 21,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    alert.message,
                                    style: const TextStyle(
                                      color: _pine,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      height: 1.35,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    '${alert.vehicleName} · ${alert.numberPlate}',
                                    style: const TextStyle(
                                      color: _muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _EmptyVehicleDetailsDrawer extends StatelessWidget {
  const _EmptyVehicleDetailsDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: const Color(0xFFF0F6F1),
            padding: const EdgeInsets.fromLTRB(23, 20, 23, 18),
            child: const Text(
              'Vehicle details',
              style: TextStyle(
                color: _pine,
                fontSize: 19,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const Expanded(
            child: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.directions_car_filled_outlined,
                      size: 44,
                      color: _muted,
                    ),
                    SizedBox(height: 14),
                    Text(
                      'Click on a vehicle to show details',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _muted,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VehicleDetailsDrawer extends StatelessWidget {
  final ApiClient api;
  final Vehicle vehicle;
  final VoidCallback onClose;
  final VoidCallback? onEdit, onArchive;
  final Future<void> Function() onMaintenanceChanged;
  const _VehicleDetailsDrawer({
    super.key,
    required this.api,
    required this.vehicle,
    required this.onClose,
    required this.onEdit,
    required this.onArchive,
    required this.onMaintenanceChanged,
  });
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              color: const Color(0xFFF0F6F1),
              padding: const EdgeInsets.fromLTRB(23, 20, 13, 10),
              child: Row(
                children: [
                  const SizedBox(width: 5),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vehicle.vehicleName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: onClose,
                    tooltip: 'Close details',
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Material(
                    color: Colors.white,
                    child: TabBar(
                      labelColor: forest,
                      unselectedLabelColor: _muted,
                      indicatorColor: forest,
                      tabs: const [
                        Tab(
                          icon: Icon(Icons.info_outline_rounded),
                          text: 'Details',
                        ),
                        Tab(
                          icon: Icon(Icons.handyman_outlined),
                          text: 'Maintenance',
                        ),
                        Tab(
                          icon: Icon(Icons.person_outline_rounded),
                          text: 'Driver',
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(23, 18, 23, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: _statusDot(vehicle.status),
                                    ),
                                  ),
                                  const SizedBox(width: 9),
                                  Text(
                                    _nice(vehicle.status),
                                    style: const TextStyle(
                                      color: _pine,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const Spacer(),
                                  Expanded(
                                    child: Text(
                                      vehicle.assignedDepot,
                                      maxLines: 2,
                                      textAlign: TextAlign.right,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: _muted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              _DetailSection(
                                title: 'Identification',
                                children: [
                                  _DetailTile(
                                    'Vehicle name',
                                    vehicle.vehicleName,
                                  ),
                                  _DetailTile(
                                    'Number plate',
                                    vehicle.numberPlate,
                                    emphasis: true,
                                  ),
                                  _DetailTile(
                                    'Vehicle type',
                                    _nice(vehicle.vehicleType),
                                  ),
                                  _DetailTile(
                                    'Manufacturer',
                                    vehicle.manufacturer,
                                  ),
                                  _DetailTile('Model', vehicle.model),
                                  _DetailTile(
                                    'Manufacture year',
                                    '${vehicle.manufactureYear}',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 15),
                              _DetailSection(
                                title: 'Specifications',
                                children: [
                                  _DetailTile('Color', vehicle.color),
                                  _DetailTile(
                                    'Seat capacity',
                                    '${vehicle.seatCapacity} seats',
                                  ),
                                  _DetailTile(
                                    'Engine capacity',
                                    '${vehicle.engineCc} CC',
                                  ),
                                  _DetailTile(
                                    'Fuel type',
                                    _nice(vehicle.fuelType),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 15),
                              _DetailSection(
                                title: 'Notes',
                                children: [
                                  _DetailTile(
                                    'Vehicle note',
                                    vehicle.notes.isEmpty ? '—' : vehicle.notes,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 15),
                              VehicleDocumentsPanel(api: api, vehicle: vehicle),
                            ],
                          ),
                        ),
                        VehicleMaintenancePanel(
                          api: api,
                          vehicle: vehicle,
                          onChanged: onMaintenanceChanged,
                        ),
                        _VehicleDriverPanel(api: api, vehicle: vehicle),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 13, 20, 18),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: _border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit vehicle'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        foregroundColor: forest,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onArchive,
                      icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                      label: const Text('Delete'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VehicleDriverPanel extends StatefulWidget {
  final ApiClient api;
  final Vehicle vehicle;

  const _VehicleDriverPanel({required this.api, required this.vehicle});

  @override
  State<_VehicleDriverPanel> createState() => _VehicleDriverPanelState();
}

class _VehicleDriverPanelState extends State<_VehicleDriverPanel> {
  DriverAssignment? _assignment;
  Driver? _driver;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final assignment = await widget.api.currentVehicleAssignment(
        widget.vehicle.id,
      );
      final driver = assignment == null
          ? null
          : await widget.api.getDriver(assignment.driverId);
      if (!mounted) return;
      setState(() {
        _assignment = assignment;
        _driver = driver;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, color: accent, size: 34),
              const SizedBox(height: 10),
              Text(
                'Unable to load assigned driver: $_error',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }
    final assignment = _assignment;
    final driver = _driver;
    if (assignment == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.person_search_rounded, size: 44, color: _muted),
              SizedBox(height: 12),
              Text(
                'No driver is currently assigned to this vehicle.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(17, 15, 17, 20),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F6F1),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _border),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: forest.withValues(alpha: .13),
                foregroundColor: forest,
                child: Text(
                  _initials(assignment.driverName),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      assignment.driverName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _pine,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      driver?.driverStatus == null
                          ? 'Currently assigned'
                          : _nice(driver!.driverStatus),
                      style: const TextStyle(
                        color: forest,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _load,
                tooltip: 'Refresh assigned driver',
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _DetailSection(
          title: 'Driver information',
          children: [
            _DetailTile(
              'Licence number',
              driver?.licenseNumber ?? assignment.licenseNumber,
              emphasis: true,
            ),
            _DetailTile('Licence type', driver?.licenseType ?? '—'),
            _DetailTile(
              'Licence expiry',
              driver == null ? '—' : _shortDate(driver.licenseExpiryDate),
            ),
            _DetailTile('Phone', driver?.phoneNumber ?? '—'),
            _DetailTile('Email', driver?.email ?? '—'),
            _DetailTile('Assigned depot', driver?.assignedDepot ?? '—'),
          ],
        ),
        const SizedBox(height: 14),
        _DetailSection(
          title: 'Current assignment',
          children: [
            _DetailTile('Vehicle', assignment.vehicleName),
            _DetailTile(
              'Number plate',
              assignment.vehicleNumberPlate,
              emphasis: true,
            ),
            _DetailTile('Assigned since', _shortDate(assignment.assignedAt)),
            _DetailTile(
              'Assignment notes',
              assignment.notes.isEmpty ? '—' : assignment.notes,
            ),
          ],
        ),
        if (driver != null && driver.notes.isNotEmpty) ...[
          const SizedBox(height: 14),
          _DetailSection(
            title: 'Driver notes',
            children: [_DetailTile('Notes', driver.notes)],
          ),
        ],
      ],
    );
  }
}

String _initials(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((part) => part.isNotEmpty)
    .take(2)
    .map((part) => part[0].toUpperCase())
    .join();

String _shortDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';

class _ProfileSignOutBar extends StatefulWidget {
  final AuthSession user;
  final VoidCallback onLogout;
  const _ProfileSignOutBar({required this.user, required this.onLogout});
  @override
  State<_ProfileSignOutBar> createState() => _ProfileSignOutBarState();
}

class _ProfileSignOutBarState extends State<_ProfileSignOutBar> {
  bool _signOutHovered = false;
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 17, 14, 17),
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(50),
              border: Border.all(color: const Color(0xFFE3E8E1)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: forest.withValues(alpha: .14),
                  radius: 20,
                  child: const Icon(Icons.person_outlined),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.user.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _pine,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        widget.user.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  onEnter: (_) => setState(() => _signOutHovered = true),
                  onExit: (_) => setState(() => _signOutHovered = false),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _signOutHovered ? accent : _panel,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _signOutHovered
                            ? accent
                            : const Color(0xFFE3E8E1),
                      ),
                      boxShadow: _signOutHovered
                          ? [
                              BoxShadow(
                                color: accent.withValues(alpha: .28),
                                blurRadius: 14,
                                offset: const Offset(0, 5),
                              ),
                            ]
                          : null,
                    ),
                    child: IconButton(
                      tooltip: 'Sign out',
                      onPressed: widget.onLogout,
                      style: IconButton.styleFrom(
                        foregroundColor: _signOutHovered
                            ? Colors.white
                            : accent,
                        shape: const CircleBorder(),
                      ),
                      icon: const Icon(Icons.logout_rounded, size: 15),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LocalNotification {
  final String message;
  final bool isError;
  const _LocalNotification(this.message, this.isError);
}

class _NotificationsCard extends StatefulWidget {
  final int alertCount;
  final bool selected;
  final bool maintenanceSelected;
  final bool driversSelected;
  final bool dashboardSelected;
  final VoidCallback onRegistryTap;
  final VoidCallback onMaintenanceTap;
  final VoidCallback onDriversTap;
  final VoidCallback onDashboardTap;
  final VoidCallback onNotificationsTap;

  const _NotificationsCard({
    super.key,
    required this.alertCount,
    required this.selected,
    required this.maintenanceSelected,
    required this.driversSelected,
    required this.dashboardSelected,
    required this.onRegistryTap,
    required this.onMaintenanceTap,
    required this.onDriversTap,
    required this.onDashboardTap,
    required this.onNotificationsTap,
  });

  @override
  State<_NotificationsCard> createState() => _NotificationsCardState();
}

class _NotificationsCardState extends State<_NotificationsCard> {
  _LocalNotification? _current;
  Timer? _autoHideTimer;

  void addNotification(String message, {bool isError = false}) {
    _autoHideTimer?.cancel();
    setState(() {
      _current = _LocalNotification(message, isError);
    });
    _autoHideTimer = Timer(const Duration(seconds: 4), _dismiss);
  }

  void _dismiss() {
    _autoHideTimer?.cancel();
    if (!mounted || _current == null) return;
    setState(() => _current = null);
  }

  Widget _moduleAction({
    required String tooltip,
    required IconData icon,
    required bool selected,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        foregroundColor: selected ? Colors.white : _pine,
        backgroundColor: selected ? forest : Colors.white,
        hoverColor: forest.withValues(alpha: .10),
        highlightColor: forest.withValues(alpha: .20),
        fixedSize: const Size.square(40),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(color: selected ? forest : _border),
        ),
      ),
      icon: Icon(icon, size: 19),
    );
  }

  @override
  void dispose() {
    _autoHideTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = _current;
    final tint = item != null && item.isError ? accent : forest;

    return Row(
      children: [
        _moduleAction(
          tooltip: 'Vehicle registry',
          icon: Icons.directions_car_filled_outlined,
          selected:
              !widget.maintenanceSelected &&
              !widget.driversSelected &&
              !widget.dashboardSelected,
          onPressed: widget.onRegistryTap,
        ),
        const SizedBox(width: 4),
        _moduleAction(
          tooltip: 'Maintenance',
          icon: Icons.handyman_outlined,
          selected: widget.maintenanceSelected,
          onPressed: widget.onMaintenanceTap,
        ),
        const SizedBox(width: 4),
        _moduleAction(
          tooltip: 'Drivers',
          icon: Icons.badge_outlined,
          selected: widget.driversSelected,
          onPressed: widget.onDriversTap,
        ),
        const SizedBox(width: 4),
        _moduleAction(
          tooltip: 'Dashboard',
          icon: Icons.dashboard_outlined,
          selected: widget.dashboardSelected,
          onPressed: widget.onDashboardTap,
        ),
        const SizedBox(width: 4),
        if (item != null)
          Expanded(
            child: Tooltip(
              message: 'Click to dismiss',
              child: FilledButton.tonal(
                onPressed: _dismiss,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: item.isError ? accent : _pine,
                  elevation: 3,
                  shadowColor: _pine.withValues(alpha: .10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(50),
                    side: BorderSide(
                      color: item.isError
                          ? accent.withValues(alpha: .35)
                          : _border,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.isError
                          ? Icons.error_outline_rounded
                          : Icons.check_circle_outline_rounded,
                      color: tint,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        item.message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.close_rounded, size: 16, color: _muted),
                  ],
                ),
              ),
            ),
          )
        else ...[
          _ReservedActionSlot(icon: Icons.tune_rounded),
          const SizedBox(width: 4),
          _ReservedActionSlot(icon: Icons.more_horiz_rounded),
          const SizedBox(width: 4),
          const Spacer(),
        ],
        const SizedBox(width: 4),
        Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              onPressed: widget.onNotificationsTap,
              tooltip: widget.selected
                  ? 'Close vehicle document alerts'
                  : 'Vehicle document alerts',
              style: IconButton.styleFrom(
                foregroundColor: widget.selected ? Colors.white : _pine,
                backgroundColor: widget.selected ? forest : Colors.white,
                hoverColor: forest.withValues(alpha: .10),
                highlightColor: forest.withValues(alpha: .20),
                fixedSize: const Size.square(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                  side: BorderSide(color: widget.selected ? forest : _border),
                ),
              ),
              icon: Icon(
                widget.selected
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_none_rounded,
              ),
            ),
            if (widget.alertCount > 0)
              Positioned(
                top: 0,
                right: 0,
                child: IgnorePointer(
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: const BoxDecoration(
                      color: accent,
                      shape: BoxShape.rectangle,
                      borderRadius: BorderRadius.all(Radius.circular(10)),
                    ),
                    child: Text(
                      widget.alertCount > 99 ? '99+' : '${widget.alertCount}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ReservedActionSlot extends StatelessWidget {
  final IconData icon;

  const _ReservedActionSlot({required this.icon});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: null,
      tooltip: 'Reserved for a future action',
      style: IconButton.styleFrom(
        disabledForegroundColor: _muted.withValues(alpha: .45),
        fixedSize: const Size.square(40),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(color: _border.withValues(alpha: .7)),
        ),
      ),
      icon: Icon(icon, size: 19),
    );
  }
}

class _DetailSection extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _DetailSection({required this.title, required this.children});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: ivory,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 13,
              color: forest,
            ),
          ),
          const SizedBox(height: 13),
          LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = constraints.maxWidth >= 310
                  ? (constraints.maxWidth - 10) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: children
                    .map((child) => SizedBox(width: tileWidth, child: child))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DetailTile extends StatelessWidget {
  final String label, value;
  final bool emphasis;
  const _DetailTile(this.label, this.value, {this.emphasis = false});
  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFE7ECE6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              color: _muted,
              fontSize: 10,
              letterSpacing: .65,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          SelectableText(
            value,
            style: TextStyle(
              color: emphasis ? forest : _pine,
              fontWeight: emphasis ? FontWeight.w900 : FontWeight.w600,
              fontSize: 13,
              height: 1.33,
            ),
          ),
        ],
      ),
    );
  }
}
