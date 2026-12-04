import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'registry_dialog_components.dart';

const _maintenanceGreen = Color(0xFF276447);
const _maintenanceInk = Color(0xFF1C3027);
const _maintenanceMuted = Color(0xFF647368);
const _maintenanceBorder = Color(0xFFE4E9E2);
const _maintenanceSurface = Color(0xFFF5F7F3);

class MaintenanceModuleScreen extends StatefulWidget {
  final ApiClient api;
  final Future<void> Function()? onChanged;

  const MaintenanceModuleScreen({super.key, required this.api, this.onChanged});

  @override
  State<MaintenanceModuleScreen> createState() =>
      _MaintenanceModuleScreenState();
}

class _MaintenanceModuleScreenState extends State<MaintenanceModuleScreen> {
  List<MaintenanceRecord> _records = const [];
  List<Vehicle> _vehicles = const [];
  bool _loading = true;
  String? _error;
  MaintenanceStatus? _filter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool loadVehicles = true}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final recordsFuture = widget.api.listMaintenanceRecords();
      final vehiclesFuture = loadVehicles ? _loadVehicles() : null;
      final records = await recordsFuture;
      final vehicles = vehiclesFuture == null
          ? _vehicles
          : await vehiclesFuture;
      if (!mounted) return;
      setState(() {
        _records = records;
        _vehicles = vehicles;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load maintenance records: $error';
        _loading = false;
      });
    }
  }

  Future<List<Vehicle>> _loadVehicles() async {
    final firstPage = await widget.api.listVehicles(size: 50);
    final vehicles = [...firstPage.items];
    for (var page = 1; page < firstPage.totalPages; page++) {
      final nextPage = await widget.api.listVehicles(page: page, size: 50);
      vehicles.addAll(nextPage.items);
    }
    return vehicles;
  }

  Future<void> _createRecord() async {
    if (_vehicles.isEmpty) {
      setState(() => _error = 'Register a vehicle before adding maintenance.');
      return;
    }
    final draft = await showDialog<_MaintenanceDraft>(
      context: context,
      builder: (context) => _MaintenanceRecordDialog(vehicles: _vehicles),
    );
    if (draft == null || !mounted) return;
    try {
      await widget.api.createMaintenanceRecord(
        vehicleId: draft.vehicleId,
        maintenanceType: draft.type,
        serviceDate: draft.serviceDate,
        workshop: draft.workshop,
        notes: draft.notes,
        maintenanceStatus: draft.status,
        cost: draft.cost,
        odometerKm: draft.odometerKm,
        nextServiceDate: draft.nextServiceDate,
      );
      await _load(loadVehicles: false);
      await widget.onChanged?.call();
    } catch (error) {
      if (mounted) setState(() => _error = 'Unable to save record: $error');
    }
  }

  Future<void> _editRecord(MaintenanceRecord record) async {
    final draft = await showDialog<_MaintenanceDraft>(
      context: context,
      builder: (context) => _MaintenanceRecordDialog(
        vehicles: _vehicles,
        selectedVehicleId: record.vehicleId,
        record: record,
      ),
    );
    if (draft == null || !mounted) return;
    try {
      await widget.api.updateMaintenanceRecord(
        recordId: record.id,
        maintenanceType: draft.type,
        serviceDate: draft.serviceDate,
        completedDate: draft.completedDate,
        workshop: draft.workshop,
        notes: draft.notes,
        cost: draft.cost,
        odometerKm: draft.odometerKm,
        nextServiceDate: draft.nextServiceDate,
      );
      await _load(loadVehicles: false);
      await widget.onChanged?.call();
    } catch (error) {
      if (mounted) setState(() => _error = 'Unable to update record: $error');
    }
  }

  Future<void> _changeStatus(
    MaintenanceRecord record,
    MaintenanceStatus status,
  ) async {
    DateTime? completedDate;
    String? cost;
    if (status == MaintenanceStatus.completed) {
      final completion = await showDialog<_CompletionDraft>(
        context: context,
        builder: (context) => _CompleteMaintenanceDialog(record: record),
      );
      if (completion == null || !mounted) return;
      completedDate = completion.completedDate;
      cost = completion.cost;
    } else {
      final confirm = await _confirmStatusChange(record, status);
      if (!confirm || !mounted) return;
    }
    try {
      await widget.api.changeMaintenanceStatus(
        recordId: record.id,
        maintenanceStatus: status,
        completedDate: completedDate,
        cost: cost,
      );
      await _load(loadVehicles: false);
      await widget.onChanged?.call();
    } catch (error) {
      if (mounted) setState(() => _error = 'Unable to update status: $error');
    }
  }

  Future<bool> _confirmStatusChange(
    MaintenanceRecord record,
    MaintenanceStatus status,
  ) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(
              'Cancel ${record.maintenanceType.label.toLowerCase()}?',
            ),
            content: Text(
              'This will mark the service for ${record.vehicleName} as cancelled.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep record'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Cancel service'),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final visibleRecords = _filter == null
        ? _records
        : _records
              .where((record) => record.maintenanceStatus == _filter)
              .toList();
    final inProgress = _records
        .where(
          (record) => record.maintenanceStatus == MaintenanceStatus.inProgress,
        )
        .length;
    final scheduled = _records
        .where(
          (record) => record.maintenanceStatus == MaintenanceStatus.scheduled,
        )
        .length;
    final completed = _records
        .where(
          (record) => record.maintenanceStatus == MaintenanceStatus.completed,
        )
        .length;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _maintenanceBorder),
        boxShadow: [
          BoxShadow(
            color: _maintenanceInk.withValues(alpha: .045),
            blurRadius: 26,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Maintenance management',
                      style: TextStyle(
                        color: _maintenanceInk,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Schedule, track, and review fleet servicing.',
                      style: TextStyle(color: _maintenanceMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh maintenance',
                onPressed: _loading ? null : () => _load(),
                icon: const Icon(Icons.refresh_rounded),
              ),
              const SizedBox(width: 6),
              FilledButton.icon(
                onPressed: _loading ? null : _createRecord,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add record'),
                style: FilledButton.styleFrom(
                  backgroundColor: _maintenanceGreen,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _MaintenanceMetric(
                label: 'Scheduled',
                value: '$scheduled',
                icon: Icons.event_available_outlined,
                color: const Color(0xFF9A6900),
              ),
              _MaintenanceMetric(
                label: 'In progress',
                value: '$inProgress',
                icon: Icons.build_circle_outlined,
                color: _maintenanceGreen,
              ),
              _MaintenanceMetric(
                label: 'Completed',
                value: '$completed',
                icon: Icons.task_alt_rounded,
                color: const Color(0xFF4964A6),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              _StatusFilterChip(
                label: 'All',
                selected: _filter == null,
                onTap: () => setState(() => _filter = null),
              ),
              for (final status in MaintenanceStatus.values)
                _StatusFilterChip(
                  label: status.label,
                  selected: _filter == status,
                  onTap: () => setState(() => _filter = status),
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            _MaintenanceError(message: _error!),
          ],
          const SizedBox(height: 10),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : visibleRecords.isEmpty
                ? _MaintenanceEmptyState(
                    message: _records.isEmpty
                        ? 'No maintenance records yet.'
                        : 'No records match this status.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 6),
                    itemCount: visibleRecords.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 9),
                    itemBuilder: (context, index) {
                      final record = visibleRecords[index];
                      return _MaintenanceRecordCard(
                        record: record,
                        showVehicle: true,
                        onEdit: () => _editRecord(record),
                        onStart: () =>
                            _changeStatus(record, MaintenanceStatus.inProgress),
                        onComplete: () =>
                            _changeStatus(record, MaintenanceStatus.completed),
                        onCancel: () =>
                            _changeStatus(record, MaintenanceStatus.cancelled),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class VehicleMaintenancePanel extends StatefulWidget {
  final ApiClient api;
  final Vehicle vehicle;
  final Future<void> Function()? onChanged;

  const VehicleMaintenancePanel({
    super.key,
    required this.api,
    required this.vehicle,
    this.onChanged,
  });

  @override
  State<VehicleMaintenancePanel> createState() =>
      _VehicleMaintenancePanelState();
}

class _VehicleMaintenancePanelState extends State<VehicleMaintenancePanel> {
  List<MaintenanceRecord> _records = const [];
  bool _loading = true;
  String? _error;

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
      final records = await widget.api.listVehicleMaintenance(
        widget.vehicle.id,
      );
      if (!mounted) return;
      setState(() {
        _records = records;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load maintenance history: $error';
        _loading = false;
      });
    }
  }

  Future<void> _createRecord() async {
    final draft = await showDialog<_MaintenanceDraft>(
      context: context,
      builder: (context) => _MaintenanceRecordDialog(
        vehicles: [widget.vehicle],
        selectedVehicleId: widget.vehicle.id,
      ),
    );
    if (draft == null || !mounted) return;
    try {
      await widget.api.createMaintenanceRecord(
        vehicleId: widget.vehicle.id,
        maintenanceType: draft.type,
        serviceDate: draft.serviceDate,
        workshop: draft.workshop,
        notes: draft.notes,
        maintenanceStatus: draft.status,
        cost: draft.cost,
        odometerKm: draft.odometerKm,
        nextServiceDate: draft.nextServiceDate,
      );
      await _load();
      await widget.onChanged?.call();
    } catch (error) {
      if (mounted) setState(() => _error = 'Unable to save record: $error');
    }
  }

  Future<void> _editRecord(MaintenanceRecord record) async {
    final draft = await showDialog<_MaintenanceDraft>(
      context: context,
      builder: (context) => _MaintenanceRecordDialog(
        vehicles: [widget.vehicle],
        selectedVehicleId: widget.vehicle.id,
        record: record,
      ),
    );
    if (draft == null || !mounted) return;
    try {
      await widget.api.updateMaintenanceRecord(
        recordId: record.id,
        maintenanceType: draft.type,
        serviceDate: draft.serviceDate,
        completedDate: draft.completedDate,
        workshop: draft.workshop,
        notes: draft.notes,
        cost: draft.cost,
        odometerKm: draft.odometerKm,
        nextServiceDate: draft.nextServiceDate,
      );
      await _load();
      await widget.onChanged?.call();
    } catch (error) {
      if (mounted) setState(() => _error = 'Unable to update record: $error');
    }
  }

  Future<void> _changeStatus(
    MaintenanceRecord record,
    MaintenanceStatus status,
  ) async {
    DateTime? completedDate;
    String? cost;
    if (status == MaintenanceStatus.completed) {
      final completion = await showDialog<_CompletionDraft>(
        context: context,
        builder: (context) => _CompleteMaintenanceDialog(record: record),
      );
      if (completion == null || !mounted) return;
      completedDate = completion.completedDate;
      cost = completion.cost;
    } else {
      final confirmed =
          await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Cancel this service?'),
              content: Text(
                'This will cancel maintenance for ${widget.vehicle.vehicleName}.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Keep record'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Cancel service'),
                ),
              ],
            ),
          ) ??
          false;
      if (!confirmed || !mounted) return;
    }
    try {
      await widget.api.changeMaintenanceStatus(
        recordId: record.id,
        maintenanceStatus: status,
        completedDate: completedDate,
        cost: cost,
      );
      await _load();
      await widget.onChanged?.call();
    } catch (error) {
      if (mounted) setState(() => _error = 'Unable to update status: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final completed = _records
        .where(
          (record) => record.maintenanceStatus == MaintenanceStatus.completed,
        )
        .toList();
    final costRecords = completed.where((record) => record.cost != null);
    final totalCents = costRecords.fold<BigInt>(
      BigInt.zero,
      (total, record) => total + _costInCents(record.cost),
    );
    final averageCents = costRecords.isEmpty
        ? null
        : totalCents ~/ BigInt.from(costRecords.length);
    final completedDates =
        completed
            .map((record) => record.completedDate ?? record.serviceDate)
            .toList()
          ..sort((a, b) => b.compareTo(a));
    final today = DateTime.now();
    final upcomingDates =
        _records
            .where(
              (record) =>
                  record.maintenanceStatus == MaintenanceStatus.scheduled ||
                  record.maintenanceStatus == MaintenanceStatus.inProgress,
            )
            .map((record) => record.nextServiceDate)
            .whereType<DateTime>()
            .where(
              (date) =>
                  !date.isBefore(DateTime(today.year, today.month, today.day)),
            )
            .toList()
          ..sort();
    final repairs = completed
        .where((record) => _repairTypes.contains(record.maintenanceType))
        .length;

    return Column(
      children: [
        Container(
          color: const Color(0xFFF0F6F1),
          padding: const EdgeInsets.fromLTRB(17, 12, 12, 12),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Maintenance history',
                  style: TextStyle(
                    color: _maintenanceInk,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Refresh history',
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh_rounded),
              ),
              FilledButton.icon(
                onPressed: _loading ? null : _createRecord,
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Add'),
                style: FilledButton.styleFrom(
                  backgroundColor: _maintenanceGreen,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            child: _MaintenanceError(message: _error!),
          ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
              : ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    _HistorySummary(
                      totalCost: totalCents,
                      completedServices: completed.length,
                      averageCost: averageCents,
                      lastService: completedDates.firstOrNull,
                      upcomingService: upcomingDates.firstOrNull,
                      repairs: repairs,
                    ),
                    const SizedBox(height: 12),
                    if (_records.isEmpty)
                      const _MaintenanceEmptyState(
                        message: 'No maintenance history for this vehicle.',
                      )
                    else
                      for (final record in _records) ...[
                        _MaintenanceRecordCard(
                          record: record,
                          showVehicle: false,
                          onEdit: () => _editRecord(record),
                          onStart: () => _changeStatus(
                            record,
                            MaintenanceStatus.inProgress,
                          ),
                          onComplete: () => _changeStatus(
                            record,
                            MaintenanceStatus.completed,
                          ),
                          onCancel: () => _changeStatus(
                            record,
                            MaintenanceStatus.cancelled,
                          ),
                        ),
                        const SizedBox(height: 9),
                      ],
                  ],
                ),
        ),
      ],
    );
  }
}

const _repairTypes = {
  MaintenanceType.engineRepair,
  MaintenanceType.tyreReplacement,
  MaintenanceType.brakeService,
  MaintenanceType.batteryReplacement,
  MaintenanceType.electricalRepair,
  MaintenanceType.other,
};

class _HistorySummary extends StatelessWidget {
  final BigInt totalCost;
  final int completedServices;
  final BigInt? averageCost;
  final DateTime? lastService;
  final DateTime? upcomingService;
  final int repairs;

  const _HistorySummary({
    required this.totalCost,
    required this.completedServices,
    required this.averageCost,
    required this.lastService,
    required this.upcomingService,
    required this.repairs,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _maintenanceSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _maintenanceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 20,
            runSpacing: 12,
            children: [
              _SummaryValue(
                label: 'Lifetime maintenance cost',
                value: _formatMoney(totalCost),
              ),
              _SummaryValue(
                label: 'Completed services',
                value: '$completedServices',
              ),
            ],
          ),
          const Divider(height: 24),
          Wrap(
            spacing: 20,
            runSpacing: 12,
            children: [
              _SummaryValue(
                label: 'Average service cost',
                value: averageCost == null ? '—' : _formatMoney(averageCost!),
              ),
              _SummaryValue(
                label: 'Last service',
                value: lastService == null ? '—' : _formatDate(lastService!),
              ),
              _SummaryValue(
                label: 'Upcoming service',
                value: upcomingService == null
                    ? '—'
                    : _formatDate(upcomingService!),
              ),
              _SummaryValue(label: 'Repairs', value: '$repairs'),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryValue extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryValue({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 110, maxWidth: 210),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _maintenanceMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _maintenanceInk,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _MaintenanceRecordCard extends StatelessWidget {
  final MaintenanceRecord record;
  final bool showVehicle;
  final VoidCallback onEdit;
  final VoidCallback onStart;
  final VoidCallback onComplete;
  final VoidCallback onCancel;

  const _MaintenanceRecordCard({
    required this.record,
    required this.showVehicle,
    required this.onEdit,
    required this.onStart,
    required this.onComplete,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(record.maintenanceStatus);
    return Container(
      margin: const EdgeInsets.only(bottom: 1),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _maintenanceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  record.maintenanceType.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _maintenanceInk,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                record.cost == null
                    ? 'Cost pending'
                    : _formatMoney(_costInCents(record.cost)),
                style: const TextStyle(
                  color: _maintenanceInk,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Maintenance actions',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 42, minHeight: 40),
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'start') onStart();
                  if (value == 'complete') onComplete();
                  if (value == 'cancel') onCancel();
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Edit record'),
                  ),
                  if (record.maintenanceStatus == MaintenanceStatus.scheduled)
                    const PopupMenuItem(
                      value: 'start',
                      child: Text('Start service'),
                    ),
                  if (record.maintenanceStatus == MaintenanceStatus.inProgress)
                    const PopupMenuItem(
                      value: 'complete',
                      child: Text('Complete service'),
                    ),
                  if (record.maintenanceStatus == MaintenanceStatus.scheduled ||
                      record.maintenanceStatus == MaintenanceStatus.inProgress)
                    const PopupMenuItem(
                      value: 'cancel',
                      child: Text('Cancel service'),
                    ),
                ],
                icon: const Icon(Icons.more_vert_rounded, size: 19),
              ),
            ],
          ),
          if (showVehicle) ...[
            const SizedBox(height: 4),
            Text(
              '${record.vehicleName} · ${record.numberPlate}',
              style: const TextStyle(
                color: _maintenanceGreen,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 5),
          Text(
            '${_formatDate(record.serviceDate)} · ${record.workshop}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _maintenanceMuted, fontSize: 11.5),
          ),
          if (record.odometerKm != null || record.nextServiceDate != null) ...[
            const SizedBox(height: 4),
            Text(
              [
                if (record.odometerKm != null)
                  '${_formatInteger(record.odometerKm!)} km',
                if (record.nextServiceDate != null)
                  'Next: ${_formatDate(record.nextServiceDate!)}',
              ].join(' · '),
              style: const TextStyle(color: _maintenanceMuted, fontSize: 11),
            ),
          ],
          if (record.notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              record.notes,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _maintenanceInk,
                fontSize: 11.5,
                height: 1.3,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  record.maintenanceStatus.label,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (record.completedDate != null) ...[
                const SizedBox(width: 9),
                Text(
                  'Completed ${_formatDate(record.completedDate!)}',
                  style: const TextStyle(
                    color: _maintenanceMuted,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _MaintenanceMetric extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _MaintenanceMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 125),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _maintenanceSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _maintenanceBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: _maintenanceMuted,
                  fontSize: 10.5,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  color: _maintenanceInk,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _StatusFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: const Color(0xFFE8F3EB),
      checkmarkColor: _maintenanceGreen,
      side: BorderSide(
        color: selected ? _maintenanceGreen : _maintenanceBorder,
      ),
      labelStyle: TextStyle(
        color: selected ? _maintenanceGreen : _maintenanceMuted,
        fontWeight: FontWeight.w700,
        fontSize: 11,
      ),
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 3),
    );
  }
}

class _MaintenanceEmptyState extends StatelessWidget {
  final String message;

  const _MaintenanceEmptyState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.build_outlined,
              color: _maintenanceMuted,
              size: 35,
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _maintenanceMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MaintenanceError extends StatelessWidget {
  final String message;

  const _MaintenanceError({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F0),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xFFF2C7C4)),
      ),
      child: Text(
        message,
        style: const TextStyle(color: Color(0xFF9F2D28), fontSize: 12),
      ),
    );
  }
}

class _MaintenanceDraft {
  final String vehicleId;
  final MaintenanceType type;
  final MaintenanceStatus status;
  final DateTime serviceDate;
  final DateTime? completedDate;
  final DateTime? nextServiceDate;
  final String? cost;
  final int? odometerKm;
  final String workshop;
  final String notes;

  const _MaintenanceDraft({
    required this.vehicleId,
    required this.type,
    required this.status,
    required this.serviceDate,
    required this.completedDate,
    required this.nextServiceDate,
    required this.cost,
    required this.odometerKm,
    required this.workshop,
    required this.notes,
  });
}

class _MaintenanceRecordDialog extends StatefulWidget {
  final List<Vehicle> vehicles;
  final String? selectedVehicleId;
  final MaintenanceRecord? record;

  const _MaintenanceRecordDialog({
    required this.vehicles,
    this.selectedVehicleId,
    this.record,
  });

  @override
  State<_MaintenanceRecordDialog> createState() =>
      _MaintenanceRecordDialogState();
}

class _MaintenanceRecordDialogState extends State<_MaintenanceRecordDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _workshop;
  late final TextEditingController _cost;
  late final TextEditingController _odometer;
  late final TextEditingController _notes;
  late String _vehicleId;
  late MaintenanceType _type;
  late MaintenanceStatus _status;
  late DateTime _serviceDate;
  DateTime? _completedDate;
  DateTime? _nextServiceDate;

  @override
  void initState() {
    super.initState();
    final record = widget.record;
    _vehicleId = widget.selectedVehicleId ?? widget.vehicles.first.id;
    _type = record?.maintenanceType ?? MaintenanceType.routineService;
    _status = record?.maintenanceStatus ?? MaintenanceStatus.scheduled;
    _serviceDate = record?.serviceDate ?? DateTime.now();
    _completedDate = record?.completedDate;
    _nextServiceDate = record?.nextServiceDate;
    _workshop = TextEditingController(text: record?.workshop ?? '');
    _cost = TextEditingController(text: record?.cost ?? '');
    _odometer = TextEditingController(
      text: record?.odometerKm?.toString() ?? '',
    );
    _notes = TextEditingController(text: record?.notes ?? '');
  }

  @override
  void dispose() {
    _workshop.dispose();
    _cost.dispose();
    _odometer.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool nextService}) async {
    final initial = nextService
        ? _nextServiceDate ?? _serviceDate
        : _serviceDate;
    final selected = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (nextService) {
        _nextServiceDate = selected;
      } else {
        _serviceDate = selected;
      }
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _MaintenanceDraft(
        vehicleId: _vehicleId,
        type: _type,
        status: _status,
        serviceDate: _serviceDate,
        completedDate: _completedDate,
        nextServiceDate: _nextServiceDate,
        cost: _cost.text.trim().isEmpty ? null : _cost.text.trim(),
        odometerKm: _odometer.text.trim().isEmpty
            ? null
            : int.parse(_odometer.text.trim()),
        workshop: _workshop.text.trim(),
        notes: _notes.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.record != null;
    final screen = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      backgroundColor: registryDialogSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SizedBox(
        width: math.min(560, screen.width - 40),
        height: math.min(740, screen.height - 32),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 12, 14),
              child: RegistryDialogHeader(
                icon: Icons.build_outlined,
                title: isEditing ? 'Edit maintenance' : 'Add maintenance',
                subtitle: isEditing
                    ? 'Update this vehicle service record'
                    : 'Record a service or maintenance event',
                onClose: () => Navigator.pop(context),
              ),
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
                  child: Column(
                    children: [
                      const RegistryDialogBanner(
                        icon: Icons.calendar_month_outlined,
                        eyebrow: 'Maintenance record',
                        title: 'Enter service details',
                        description: 'Keep a complete maintenance history for this vehicle.',
                      ),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final fieldWidth = constraints.maxWidth > 500
                              ? (constraints.maxWidth - 14) / 2
                              : constraints.maxWidth;
                          return Wrap(
                            spacing: 14,
                            runSpacing: 12,
                            children: [
                              if (widget.selectedVehicleId == null)
                                SizedBox(
                                  width: constraints.maxWidth,
                                  child: RegistryFormField(
                                    label: 'Vehicle',
                                    requiredField: true,
                                    child: DropdownButtonFormField<String>(
                                      isExpanded: true,
                                      initialValue: _vehicleId,
                                      decoration: registryInputDecoration(
                                        prefixIcon: const Icon(
                                          Icons.directions_car_filled_outlined,
                                          size: 19,
                                          color: registryDialogGreen,
                                        ),
                                      ),
                                      items: [
                                        for (final vehicle in widget.vehicles)
                                          DropdownMenuItem(
                                            value: vehicle.id,
                                            child: Text(
                                              '${vehicle.vehicleName} · ${vehicle.numberPlate}',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                      ],
                                      onChanged: (value) {
                                        if (value != null) {
                                          setState(() => _vehicleId = value);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              SizedBox(
                                width: fieldWidth,
                                child: RegistryFormField(
                                  label: 'Maintenance type',
                                  requiredField: true,
                                  child:
                                      DropdownButtonFormField<MaintenanceType>(
                                        isExpanded: true,
                                        initialValue: _type,
                                        decoration: registryInputDecoration(
                                          prefixIcon: const Icon(
                                            Icons.build_outlined,
                                            size: 19,
                                            color: registryDialogGreen,
                                          ),
                                        ),
                                        items: [
                                          for (final type
                                              in MaintenanceType.values)
                                            DropdownMenuItem(
                                              value: type,
                                              child: Text(type.label),
                                            ),
                                        ],
                                        onChanged: (value) {
                                          if (value != null) {
                                            setState(() => _type = value);
                                          }
                                        },
                                      ),
                                ),
                              ),
                              if (!isEditing)
                                SizedBox(
                                  width: fieldWidth,
                                  child: RegistryFormField(
                                    label: 'Initial status',
                                    requiredField: true,
                                    child:
                                        DropdownButtonFormField<
                                          MaintenanceStatus
                                        >(
                                          isExpanded: true,
                                          initialValue: _status,
                                          decoration: registryInputDecoration(
                                            prefixIcon: const Icon(
                                              Icons.layers_outlined,
                                              size: 19,
                                              color: registryDialogGreen,
                                            ),
                                          ),
                                          items: const [
                                            DropdownMenuItem(
                                              value:
                                                  MaintenanceStatus.scheduled,
                                              child: Text('Scheduled'),
                                            ),
                                            DropdownMenuItem(
                                              value:
                                                  MaintenanceStatus.inProgress,
                                              child: Text('In progress'),
                                            ),
                                          ],
                                          onChanged: (value) {
                                            if (value != null) {
                                              setState(() => _status = value);
                                            }
                                          },
                                        ),
                                  ),
                                ),
                              SizedBox(
                                width: fieldWidth,
                                child: _DateField(
                                  label: 'Service date',
                                  value: _formatDate(_serviceDate),
                                  requiredField: true,
                                  onTap: () => _pickDate(nextService: false),
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: _DateField(
                                  label: 'Next service date',
                                  value: _nextServiceDate == null
                                      ? 'Not set'
                                      : _formatDate(_nextServiceDate!),
                                  onTap: () => _pickDate(nextService: true),
                                  onClear: _nextServiceDate == null
                                      ? null
                                      : () => setState(
                                          () => _nextServiceDate = null,
                                        ),
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: RegistryFormField(
                                  label: 'Workshop',
                                  child: TextFormField(
                                    controller: _workshop,
                                    maxLength: 150,
                                    decoration: registryInputDecoration(
                                      hintText: 'e.g. Central Workshop',
                                      prefixIcon: const Icon(
                                        Icons.storefront_outlined,
                                        size: 19,
                                        color: registryDialogGreen,
                                      ),
                                    ).copyWith(counterText: ''),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: RegistryFormField(
                                  label: 'Cost (BDT, optional)',
                                  child: TextFormField(
                                    controller: _cost,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'^\d{0,10}(\.\d{0,2})?$'),
                                      ),
                                    ],
                                    decoration: registryInputDecoration(
                                      hintText: 'e.g. 15,000',
                                      prefixIcon: const Icon(
                                        Icons.payments_outlined,
                                        size: 19,
                                        color: registryDialogGreen,
                                      ),
                                    ),
                                    validator: (value) {
                                      final text = value?.trim() ?? '';
                                      if (text.isNotEmpty &&
                                          !RegExp(r'^\d{1,10}(\.\d{1,2})?$')
                                              .hasMatch(text)) {
                                        return 'Use up to 10 digits and 2 decimals';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: RegistryFormField(
                                  label: 'Odometer (km, optional)',
                                  child: TextFormField(
                                    controller: _odometer,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    decoration: registryInputDecoration(
                                      hintText: 'e.g. 45,230',
                                      prefixIcon: const Icon(
                                        Icons.speed_outlined,
                                        size: 19,
                                        color: registryDialogGreen,
                                      ),
                                    ),
                                    validator: (value) =>
                                        value != null &&
                                            value.trim().length > 18
                                        ? 'Odometer value is too large'
                                        : null,
                                  ),
                                ),
                              ),
                              if (_status == MaintenanceStatus.completed &&
                                  isEditing)
                                SizedBox(
                                  width: fieldWidth,
                                  child: _DateField(
                                    label: 'Completed date',
                                    value: _completedDate == null
                                        ? 'Choose date'
                                        : _formatDate(_completedDate!),
                                    requiredField: true,
                                    onTap: _pickCompletedDate,
                                  ),
                                ),
                              SizedBox(
                                width: constraints.maxWidth,
                                child: RegistryFormField(
                                  label: 'Notes (optional)',
                                  child: TextFormField(
                                    controller: _notes,
                                    minLines: 3,
                                    maxLines: 3,
                                    maxLength: 5000,
                                    decoration: registryInputDecoration(
                                      hintText: 'Add service details, replaced parts, or other notes...',
                                      prefixIcon: const Icon(
                                        Icons.notes_outlined,
                                        size: 19,
                                        color: registryDialogGreen,
                                      ),
                                      alignLabelWithHint: true,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 20, 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: registryDialogGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 15,
                      ),
                    ),
                    icon: Icon(
                      isEditing ? Icons.save_outlined : Icons.build_outlined,
                    ),
                    label: Text(isEditing ? 'Save changes' : 'Add record'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickCompletedDate() async {
    final initialDate =
        _completedDate == null || _completedDate!.isBefore(_serviceDate)
        ? _serviceDate
        : _completedDate!;
    final selected = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: _serviceDate,
      lastDate: DateTime(2100),
    );
    if (selected != null && mounted) {
      setState(() => _completedDate = selected);
    }
  }
}

class _DateField extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final bool requiredField;

  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
    this.requiredField = false,
  });

  @override
  Widget build(BuildContext context) {
    return RegistryFormField(
      label: label,
      requiredField: requiredField,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: InputDecorator(
          decoration: registryInputDecoration(
            prefixIcon: const Icon(
              Icons.calendar_month_outlined,
              size: 19,
              color: registryDialogGreen,
            ),
            suffixIcon: onClear == null
                ? null
                : IconButton(
                    tooltip: 'Clear date',
                    onPressed: onClear,
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: value == 'Not set'
                    ? registryDialogMuted
                    : registryDialogInk,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompletionDraft {
  final DateTime completedDate;
  final String? cost;

  const _CompletionDraft({required this.completedDate, required this.cost});
}

class _CompleteMaintenanceDialog extends StatefulWidget {
  final MaintenanceRecord record;

  const _CompleteMaintenanceDialog({required this.record});

  @override
  State<_CompleteMaintenanceDialog> createState() =>
      _CompleteMaintenanceDialogState();
}

class _CompleteMaintenanceDialogState
    extends State<_CompleteMaintenanceDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _cost;
  late DateTime _completedDate;

  @override
  void initState() {
    super.initState();
    _completedDate = DateTime.now();
    _cost = TextEditingController(text: widget.record.cost ?? '');
  }

  @override
  void dispose() {
    _cost.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _completedDate.isBefore(widget.record.serviceDate)
          ? widget.record.serviceDate
          : _completedDate,
      firstDate: widget.record.serviceDate,
      lastDate: DateTime(2100),
    );
    if (date != null && mounted) setState(() => _completedDate = date);
  }

  void _complete() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _CompletionDraft(
        completedDate: _completedDate,
        cost: _cost.text.trim().isEmpty ? null : _cost.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Complete maintenance'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _DateField(
              label: 'Completed date',
              value: _formatDate(_completedDate),
              onTap: _pickDate,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _cost,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                  RegExp(r'^\d{0,10}(\.\d{0,2})?$'),
                ),
              ],
              decoration: const InputDecoration(
                labelText: 'Final cost (optional)',
                prefixText: '৳ ',
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isNotEmpty &&
                    !RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(text)) {
                  return 'Use up to 10 digits and 2 decimals';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Back'),
        ),
        FilledButton(
          onPressed: _complete,
          style: FilledButton.styleFrom(backgroundColor: _maintenanceGreen),
          child: const Text('Complete'),
        ),
      ],
    );
  }
}

Color _statusColor(MaintenanceStatus status) => switch (status) {
  MaintenanceStatus.scheduled => const Color(0xFF9A6900),
  MaintenanceStatus.inProgress => _maintenanceGreen,
  MaintenanceStatus.completed => const Color(0xFF4964A6),
  MaintenanceStatus.cancelled => _maintenanceMuted,
};

BigInt _costInCents(String? value) {
  if (value == null || value.isEmpty) return BigInt.zero;
  final parts = value.split('.');
  final whole = BigInt.tryParse(parts.first) ?? BigInt.zero;
  final fraction = parts.length > 1
      ? parts[1].padRight(2, '0').substring(0, 2)
      : '00';
  return whole * BigInt.from(100) + (BigInt.tryParse(fraction) ?? BigInt.zero);
}

String _formatMoney(BigInt cents) {
  final whole = (cents ~/ BigInt.from(100)).toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (match) => '${match[1]},',
  );
  final fractional = (cents % BigInt.from(100)).toString().padLeft(2, '0');
  return '৳$whole.$fractional';
}

String _formatInteger(int value) => value.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
  (match) => '${match[1]},',
);

String _formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}
