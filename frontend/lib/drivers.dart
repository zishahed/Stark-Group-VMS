import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'main.dart' show accent, forest, ink;
import 'registry_dialog_components.dart';

const _driverMuted = Color(0xFF647368);
const _driverBorder = Color(0xFFE4E9E2);
const _driverPanel = Color(0xFFF1F2EE);

class DriversRegistryScreen extends StatefulWidget {
  final ApiClient api;
  final Future<void> Function() onChanged;

  const DriversRegistryScreen({
    super.key,
    required this.api,
    required this.onChanged,
  });

  @override
  State<DriversRegistryScreen> createState() => _DriversRegistryScreenState();
}

class _DriversRegistryScreenState extends State<DriversRegistryScreen> {
  final _search = TextEditingController();
  List<Driver> _drivers = const [];
  List<Vehicle> _vehicles = const [];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final values = await Future.wait<Object>([
        widget.api.listDrivers(),
        widget.api.listVehicles(page: 0, size: 50),
      ]);
      final firstVehiclePage = values[1] as VehiclePage;
      final laterVehiclePages = await Future.wait(
        List.generate(
          firstVehiclePage.totalPages > 0 ? firstVehiclePage.totalPages - 1 : 0,
          (index) => widget.api.listVehicles(page: index + 1, size: 50),
        ),
      );
      if (!mounted) return;
      setState(() {
        _drivers = values[0] as List<Driver>;
        _vehicles = [
          ...firstVehiclePage.items,
          for (final page in laterVehiclePages) ...page.items,
        ];
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage('Unable to load drivers: $error', isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? accent : forest,
        ),
      );
  }

  Future<void> _refreshAfterChange(String message) async {
    await _load();
    await widget.onChanged();
    if (mounted) _showMessage(message);
  }

  Future<void> _addDriver() async {
    final request = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _DriverFormDialog(),
    );
    if (request == null || !mounted) return;
    try {
      await widget.api.createDriver(request);
      await _refreshAfterChange('Driver added.');
    } catch (error) {
      if (mounted) _showMessage('Unable to add driver: $error', isError: true);
    }
  }

  Future<void> _editDriver(Driver driver) async {
    final request = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _DriverFormDialog(driver: driver),
    );
    if (request == null || !mounted) return;
    try {
      await widget.api.updateDriver(driver.id, request);
      await _refreshAfterChange('Driver details updated.');
    } catch (error) {
      if (mounted) {
        _showMessage('Unable to update driver: $error', isError: true);
      }
    }
  }

  Future<void> _changeStatus(Driver driver, String status) async {
    try {
      await widget.api.changeDriverStatus(driver.id, status);
      await _refreshAfterChange('Driver status updated.');
    } catch (error) {
      if (mounted) {
        _showMessage('Unable to update driver status: $error', isError: true);
      }
    }
  }

  Future<void> _deleteDriver(Driver driver) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete driver?'),
        content: Text(
          'Delete ${driver.fullName}? Driver history will remain in the system.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: accent),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.api.deleteDriver(driver.id);
      await _refreshAfterChange('Driver deleted.');
    } catch (error) {
      if (mounted) {
        _showMessage('Unable to delete driver: $error', isError: true);
      }
    }
  }

  Future<void> _assignDriver() async {
    final candidates = _drivers.where((driver) => driver.available).toList();
    if (candidates.isEmpty || _vehicles.isEmpty) {
      _showMessage(
        candidates.isEmpty
            ? 'There are no eligible drivers to assign.'
            : 'Register a vehicle before assigning a driver.',
        isError: true,
      );
      return;
    }
    final selection = await showDialog<_AssignmentSelection>(
      context: context,
      builder: (_) =>
          _AssignmentDialog(drivers: candidates, vehicles: _vehicles),
    );
    if (selection == null || !mounted) return;
    try {
      await widget.api.assignDriver(
        vehicleId: selection.vehicleId,
        driverId: selection.driverId,
        notes: selection.notes,
      );
      await _refreshAfterChange('Driver assigned to vehicle.');
    } catch (error) {
      if (mounted) {
        _showMessage('Unable to assign driver: $error', isError: true);
      }
    }
  }

  Future<void> _endAssignment(Driver driver) async {
    final assignmentId = driver.currentAssignmentId;
    if (assignmentId == null) return;
    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End vehicle assignment'),
        content: TextField(
          controller: reasonController,
          maxLength: 255,
          decoration: const InputDecoration(
            labelText: 'Reason (optional)',
            hintText: 'For example, route change',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, reasonController.text),
            child: const Text('End assignment'),
          ),
        ],
      ),
    );
    reasonController.dispose();
    if (reason == null || !mounted) return;
    try {
      await widget.api.endDriverAssignment(
        assignmentId: assignmentId,
        endReason: reason,
      );
      await _refreshAfterChange('Vehicle assignment ended.');
    } catch (error) {
      if (mounted) {
        _showMessage('Unable to end assignment: $error', isError: true);
      }
    }
  }

  Future<void> _showHistory(Driver driver) async {
    try {
      final history = await widget.api.listDriverAssignments(driver.id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('${driver.fullName} - assignment history'),
          content: SizedBox(
            width: 460,
            child: history.isEmpty
                ? const Text('No vehicle assignments yet.')
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: history.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, color: _driverBorder),
                    itemBuilder: (context, index) {
                      final assignment = history[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(assignment.vehicleName),
                        subtitle: Text(
                          '${assignment.vehicleNumberPlate}\n'
                          '${_date(assignment.assignedAt)} - '
                          '${assignment.endedAt == null ? 'Current' : _date(assignment.endedAt!)}',
                        ),
                        isThreeLine: true,
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Unable to load assignment history: $error',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final drivers = _drivers
        .where(
          (driver) =>
              driver.fullName.toLowerCase().contains(_query) ||
              driver.licenseNumber.toLowerCase().contains(_query) ||
              driver.phoneNumber.toLowerCase().contains(_query) ||
              driver.assignedDepot.toLowerCase().contains(_query),
        )
        .toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _driverBorder),
        boxShadow: [
          BoxShadow(
            color: ink.withValues(alpha: .045),
            blurRadius: 24,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Drivers',
                      style: TextStyle(
                        color: ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_drivers.length} registered driver${_drivers.length == 1 ? '' : 's'}',
                      style: const TextStyle(color: _driverMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: _loading ? null : _assignDriver,
                icon: const Icon(Icons.link_rounded, size: 17),
                label: const Text('Assign driver'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _loading ? null : _addDriver,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                label: const Text('Add driver'),
              ),
              IconButton(
                tooltip: 'Refresh drivers',
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
            decoration: const InputDecoration(
              hintText: 'Search name, licence, phone, or depot',
              prefixIcon: Icon(Icons.search_rounded),
              isDense: true,
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : drivers.isEmpty
                ? Center(
                    child: Text(
                      _drivers.isEmpty
                          ? 'No drivers registered yet.'
                          : 'No drivers match your search.',
                      style: const TextStyle(color: _driverMuted),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 900 ? 2 : 1;
                      final cardWidth =
                          (constraints.maxWidth - 12 * (columns - 1)) / columns;
                      return SingleChildScrollView(
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            for (var index = 0; index < drivers.length; index++)
                              SizedBox(
                                width: cardWidth,
                                child: _driverCard(
                                  drivers[index],
                                  _drivers.indexOf(drivers[index]) + 1,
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

  Widget _driverCard(Driver driver, int number) {
    final assigned = driver.currentAssignmentId != null;
    final statusLabel = assigned
        ? 'Assigned'
        : switch (driver.driverStatus) {
            'ON_LEAVE' => 'On leave',
            'INACTIVE' => 'Inactive',
            _ => driver.available ? 'Available' : 'Licence expired',
          };
    final statusColor = assigned
        ? forest
        : driver.driverStatus == 'ON_LEAVE'
        ? const Color(0xFFB77B16)
        : driver.driverStatus == 'INACTIVE' || !driver.available
        ? accent
        : forest;
    final initials = driver.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _driverPanel,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _driverBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFE4F0E9),
                foregroundColor: forest,
                child: Text(
                  initials,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      driver.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'DRV-${number.toString().padLeft(3, '0')} · ${driver.licenseNumber}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _driverMuted,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Driver actions',
                onSelected: (action) {
                  switch (action) {
                    case 'edit':
                      _editDriver(driver);
                    case 'active':
                    case 'on_leave':
                    case 'inactive':
                      _changeStatus(driver, switch (action) {
                        'on_leave' => 'ON_LEAVE',
                        'inactive' => 'INACTIVE',
                        _ => 'ACTIVE',
                      });
                    case 'history':
                      _showHistory(driver);
                    case 'delete':
                      _deleteDriver(driver);
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit details')),
                  PopupMenuItem(value: 'active', child: Text('Set active')),
                  PopupMenuItem(value: 'on_leave', child: Text('Set on leave')),
                  PopupMenuItem(value: 'inactive', child: Text('Set inactive')),
                  PopupMenuItem(
                    value: 'history',
                    child: Text('Assignment history'),
                  ),
                  PopupMenuItem(value: 'delete', child: Text('Delete driver')),
                ],
                icon: const Icon(Icons.more_vert_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                assigned
                    ? Icons.directions_car_outlined
                    : Icons.person_outline_rounded,
                size: 15,
                color: statusColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  assigned
                      ? '${driver.currentVehicleName} · ${driver.currentVehicleNumberPlate}'
                      : 'No vehicle assigned',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            '${driver.phoneNumber} · ${driver.assignedDepot}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _driverMuted, fontSize: 10.5),
          ),
          const SizedBox(height: 4),
          Text(
            'Licence expires ${_date(driver.licenseExpiryDate)}',
            style: TextStyle(
              color: driver.licenseExpiryDate.isBefore(DateTime.now())
                  ? accent
                  : _driverMuted,
              fontSize: 10.5,
            ),
          ),
          if (assigned) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => _endAssignment(driver),
                icon: const Icon(Icons.link_off_rounded, size: 16),
                label: const Text('End assignment'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DriverFormDialog extends StatefulWidget {
  final Driver? driver;

  const _DriverFormDialog({this.driver});

  @override
  State<_DriverFormDialog> createState() => _DriverFormDialogState();
}

class _DriverFormDialogState extends State<_DriverFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fullName;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _licenseNumber;
  late final TextEditingController _licenseType;
  late final TextEditingController _depot;
  late final TextEditingController _notes;
  late DateTime _licenseExpiry;
  late DateTime _joiningDate;
  late String _status;

  @override
  void initState() {
    super.initState();
    final driver = widget.driver;
    final today = DateTime.now();
    _fullName = TextEditingController(text: driver?.fullName ?? '');
    _phone = TextEditingController(text: driver?.phoneNumber ?? '');
    _email = TextEditingController(text: driver?.email ?? '');
    _licenseNumber = TextEditingController(text: driver?.licenseNumber ?? '');
    _licenseType = TextEditingController(text: driver?.licenseType ?? '');
    _depot = TextEditingController(text: driver?.assignedDepot ?? '');
    _notes = TextEditingController(text: driver?.notes ?? '');
    _licenseExpiry =
        driver?.licenseExpiryDate ??
        DateTime(today.year + 1, today.month, today.day);
    _joiningDate = driver?.joiningDate ?? today;
    _status = driver?.driverStatus ?? 'ACTIVE';
  }

  @override
  void dispose() {
    _fullName.dispose();
    _phone.dispose();
    _email.dispose();
    _licenseNumber.dispose();
    _licenseType.dispose();
    _depot.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate({
    required DateTime initial,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
    );
    if (date != null && mounted) setState(() => onPicked(date));
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required.' : null;

  Widget _textField({
    required String label,
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    bool requiredField = true,
    String? Function(String?)? validator,
  }) {
    return RegistryFormField(
      label: label,
      requiredField: requiredField,
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: registryInputDecoration(
          hintText: hint,
          prefixIcon: Icon(icon, size: 19, color: registryDialogGreen),
        ),
        validator: validator,
      ),
    );
  }

  Widget _dateField({
    required String label,
    required DateTime value,
    required VoidCallback onTap,
  }) {
    return RegistryFormField(
      label: label,
      requiredField: true,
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
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(_date(value)),
          ),
        ),
      ),
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, {
      'fullName': _fullName.text.trim(),
      'phoneNumber': _phone.text.trim(),
      'email': _email.text.trim().isEmpty ? null : _email.text.trim(),
      'licenseNumber': _licenseNumber.text.trim(),
      'licenseType': _licenseType.text.trim(),
      'licenseExpiryDate': _isoDate(_licenseExpiry),
      'joiningDate': _isoDate(_joiningDate),
      'assignedDepot': _depot.text.trim(),
      'driverStatus': _status,
      'notes': _notes.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final title = widget.driver == null ? 'Add driver' : 'Edit driver';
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
                icon: Icons.person_outline_rounded,
                title: title,
                subtitle: widget.driver == null
                    ? 'Create a new driver record for your fleet'
                    : 'Update this driver’s fleet information',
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
                        icon: Icons.badge_outlined,
                        eyebrow: 'Driver information',
                        title: 'Enter the driver’s details',
                        description: 'Licence information helps track validity and compliance.',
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
                              SizedBox(
                                width: fieldWidth,
                                child: _textField(
                                  label: 'Full name',
                                  controller: _fullName,
                                  hint: 'e.g. Karim Rahman',
                                  icon: Icons.person_outline_rounded,
                                  validator: _required,
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: _textField(
                                  label: 'Phone number',
                                  controller: _phone,
                                  hint: 'e.g. 01712-345678',
                                  icon: Icons.call_outlined,
                                  keyboardType: TextInputType.phone,
                                  validator: _required,
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: _textField(
                                  label: 'Email (optional)',
                                  controller: _email,
                                  hint: 'e.g. karim@example.com',
                                  icon: Icons.mail_outline_rounded,
                                  keyboardType: TextInputType.emailAddress,
                                  requiredField: false,
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return null;
                                    }
                                    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                            .hasMatch(value.trim())
                                        ? null
                                        : 'Enter a valid email address';
                                  },
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: _textField(
                                  label: 'Licence number',
                                  controller: _licenseNumber,
                                  hint: 'e.g. BGD1234567',
                                  icon: Icons.badge_outlined,
                                  validator: _required,
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: _textField(
                                  label: 'Licence type',
                                  controller: _licenseType,
                                  hint: 'e.g. Professional',
                                  icon: Icons.directions_car_outlined,
                                  validator: _required,
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: _dateField(
                                  label: 'Licence expiry date',
                                  value: _licenseExpiry,
                                  onTap: () => _pickDate(
                                    initial: _licenseExpiry,
                                    onPicked: (date) => _licenseExpiry = date,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: _dateField(
                                  label: 'Joining date',
                                  value: _joiningDate,
                                  onTap: () => _pickDate(
                                    initial: _joiningDate,
                                    onPicked: (date) => _joiningDate = date,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: RegistryFormField(
                                  label: 'Driver status',
                                  requiredField: true,
                                  child: DropdownButtonFormField<String>(
                                    isExpanded: true,
                                    initialValue: _status,
                                    decoration: registryInputDecoration(
                                      prefixIcon: const Icon(
                                        Icons.circle,
                                        size: 14,
                                        color: registryDialogGreen,
                                      ),
                                    ),
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'ACTIVE',
                                        child: Text('Active'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'ON_LEAVE',
                                        child: Text('On leave'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'INACTIVE',
                                        child: Text('Inactive'),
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
                                width: constraints.maxWidth,
                                child: _textField(
                                  label: 'Assigned depot',
                                  controller: _depot,
                                  hint: 'e.g. Head Office / Dhaka',
                                  icon: Icons.location_on_outlined,
                                  validator: _required,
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
                                    decoration: registryInputDecoration(
                                      hintText:
                                          'Add any additional information...',
                                      alignLabelWithHint: true,
                                      prefixIcon: const Icon(
                                        Icons.notes_outlined,
                                        size: 19,
                                        color: registryDialogGreen,
                                      ),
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
                      widget.driver == null
                          ? Icons.person_add_alt_1_rounded
                          : Icons.save_outlined,
                    ),
                    label: Text(
                      widget.driver == null ? 'Save driver' : 'Save changes',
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

class _AssignmentSelection {
  final String vehicleId;
  final String driverId;
  final String notes;

  const _AssignmentSelection(this.vehicleId, this.driverId, this.notes);
}

class _AssignmentDialog extends StatefulWidget {
  final List<Driver> drivers;
  final List<Vehicle> vehicles;

  const _AssignmentDialog({required this.drivers, required this.vehicles});

  @override
  State<_AssignmentDialog> createState() => _AssignmentDialogState();
}

class _AssignmentDialogState extends State<_AssignmentDialog> {
  String? _vehicleId;
  String? _driverId;
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      backgroundColor: registryDialogSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SizedBox(
        width: math.min(560, screen.width - 40),
        height: math.min(600, screen.height - 32),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 12, 14),
              child: RegistryDialogHeader(
                icon: Icons.link_rounded,
                title: 'Assign driver',
                subtitle: 'Link an eligible driver to a vehicle',
                onClose: () => Navigator.pop(context),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
                child: Column(
                  children: [
                    const RegistryDialogBanner(
                      icon: Icons.directions_car_filled_outlined,
                      eyebrow: 'Driver–vehicle assignment',
                      title: 'Select the vehicle and driver',
                      description: 'Eligible drivers are active, available, and have a valid licence.',
                    ),
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final fieldWidth = constraints.maxWidth > 500
                            ? (constraints.maxWidth - 14) / 2
                            : constraints.maxWidth;
                        return Wrap(
                          spacing: 14,
                          runSpacing: 12,
                          children: [
                            SizedBox(
                              width: fieldWidth,
                              child: RegistryFormField(
                                label: 'Vehicle',
                                requiredField: true,
                                child: DropdownButtonFormField<String>(
                                  initialValue: _vehicleId,
                                  isExpanded: true,
                                  decoration: registryInputDecoration(
                                    hintText: 'Choose a vehicle',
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
                                    setState(() => _vehicleId = value);
                                  },
                                ),
                              ),
                            ),
                            SizedBox(
                              width: fieldWidth,
                              child: RegistryFormField(
                                label: 'Eligible driver',
                                requiredField: true,
                                child: DropdownButtonFormField<String>(
                                  initialValue: _driverId,
                                  isExpanded: true,
                                  decoration: registryInputDecoration(
                                    hintText: 'Choose an eligible driver',
                                    prefixIcon: const Icon(
                                      Icons.badge_outlined,
                                      size: 19,
                                      color: registryDialogGreen,
                                    ),
                                  ),
                                  items: [
                                    for (final driver in widget.drivers)
                                      DropdownMenuItem(
                                        value: driver.id,
                                        child: Text(
                                          '${driver.fullName} · ${driver.licenseNumber}',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (value) {
                                    setState(() => _driverId = value);
                                  },
                                ),
                              ),
                            ),
                            SizedBox(
                              width: constraints.maxWidth,
                              child: RegistryFormField(
                                label: 'Assignment notes (optional)',
                                child: TextField(
                                  controller: _notes,
                                  minLines: 2,
                                  maxLines: 2,
                                  decoration: registryInputDecoration(
                                    hintText:
                                        'Add route details or other notes...',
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
                    onPressed: _vehicleId == null || _driverId == null
                        ? null
                        : () => Navigator.pop(
                            context,
                            _AssignmentSelection(
                              _vehicleId!,
                              _driverId!,
                              _notes.text.trim(),
                            ),
                          ),
                    style: FilledButton.styleFrom(
                      backgroundColor: registryDialogGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 15,
                      ),
                    ),
                    icon: const Icon(Icons.link_rounded),
                    label: const Text('Assign driver'),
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

String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String _date(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
