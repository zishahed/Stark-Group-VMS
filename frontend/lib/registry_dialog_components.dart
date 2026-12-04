import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';

const registryDialogSurface = Color(0xFFFCF8F5);
const registryDialogGreen = Color(0xFF2B8554);
const registryDialogInk = Color(0xFF24342B);
const registryDialogMuted = Color(0xFF647368);
const registryDialogPanel = Color(0xFFEAF2E8);
const registryDialogBorder = Color(0xFFD8E1D8);

InputDecoration registryInputDecoration({
  String? hintText,
  Widget? prefixIcon,
  Widget? suffixIcon,
  bool alignLabelWithHint = false,
}) {
  return InputDecoration(
    hintText: hintText,
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    alignLabelWithHint: alignLabelWithHint,
    filled: true,
    fillColor: Colors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: registryDialogBorder),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: registryDialogBorder),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: registryDialogGreen, width: 1.4),
    ),
  );
}

class RegistryDialogHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onClose;

  const RegistryDialogHeader({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: registryDialogPanel,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: registryDialogGreen, size: 29),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: registryDialogInk,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: registryDialogMuted,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Close',
          onPressed: onClose,
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );
  }
}

class RegistryDialogBanner extends StatelessWidget {
  final IconData icon;
  final String eyebrow;
  final String title;
  final String description;

  const RegistryDialogBanner({
    super.key,
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: registryDialogPanel,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFF7FBF5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: registryDialogGreen, size: 25),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow.toUpperCase(),
                  style: const TextStyle(
                    color: registryDialogMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .7,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: const TextStyle(
                    color: registryDialogInk,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  description,
                  style: const TextStyle(
                    color: registryDialogMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class RegistryFormField extends StatelessWidget {
  final String label;
  final Widget child;
  final bool requiredField;

  const RegistryFormField({
    super.key,
    required this.label,
    required this.child,
    this.requiredField = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: label,
            style: const TextStyle(
              color: registryDialogInk,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
            children: [
              if (requiredField)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: Color(0xFFC94343)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        child,
      ],
    );
  }
}

const registryPageSize = 6;

class RegistryPagination extends StatelessWidget {
  final int page;
  final int totalCount;
  final String itemLabel;
  final ValueChanged<int> onPageChanged;

  const RegistryPagination({
    super.key,
    required this.page,
    required this.totalCount,
    required this.itemLabel,
    required this.onPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    final totalPages = (totalCount / registryPageSize).ceil();
    final safePage = totalPages == 0 ? 0 : page.clamp(0, totalPages - 1);
    final from = totalCount == 0 ? 0 : safePage * registryPageSize + 1;
    final to = (safePage + 1) * registryPageSize < totalCount
        ? (safePage + 1) * registryPageSize
        : totalCount;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Showing $from–$to of $totalCount $itemLabel',
              style: const TextStyle(color: registryDialogMuted, fontSize: 11),
            ),
          ),
          IconButton(
            tooltip: 'Previous page',
            visualDensity: VisualDensity.compact,
            onPressed: safePage > 0 ? () => onPageChanged(safePage - 1) : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Text(
            totalPages == 0 ? '0 / 0' : '${safePage + 1} / $totalPages',
            style: const TextStyle(
              color: registryDialogInk,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          IconButton(
            tooltip: 'Next page',
            visualDensity: VisualDensity.compact,
            onPressed: safePage + 1 < totalPages
                ? () => onPageChanged(safePage + 1)
                : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class VehicleSuggestiveField extends StatefulWidget {
  final List<Vehicle> vehicles;
  final String? selectedVehicleId;
  final ValueChanged<Vehicle?> onChanged;

  const VehicleSuggestiveField({
    super.key,
    required this.vehicles,
    required this.selectedVehicleId,
    required this.onChanged,
  });

  @override
  State<VehicleSuggestiveField> createState() => _VehicleSuggestiveFieldState();
}

class _VehicleSuggestiveFieldState extends State<VehicleSuggestiveField> {
  int _searchGeneration = 0;
  Timer? _debounceTimer;
  bool _searching = false;
  FocusNode? _fieldFocusNode;
  TextEditingController? _fieldController;

  String _vehicleLabel(Vehicle vehicle) =>
      '${vehicle.vehicleName} · ${vehicle.numberPlate}';

  Future<Iterable<Vehicle>> _optionsBuilder(TextEditingValue value) async {
    final generation = ++_searchGeneration;
    final query = value.text.trim().toLowerCase();
    if (query.isEmpty) return const [];

    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted || generation != _searchGeneration) return const [];

    return widget.vehicles
        .where((vehicle) {
          final searchable =
              '${vehicle.vehicleName} ${vehicle.numberPlate} '
                      '${vehicle.manufacturer} ${vehicle.model} ${vehicle.assignedDepot}'
                  .toLowerCase();
          return searchable.contains(query);
        })
        .take(8);
  }

  void _handleQueryChanged(String value) {
    widget.onChanged(null);
    _debounceTimer?.cancel();
    if (value.trim().isEmpty) {
      setState(() => _searching = false);
      return;
    }

    setState(() => _searching = true);
    _debounceTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _searching = false);
    });
  }

  void _handleFocusChange() {
    final controller = _fieldController;
    if (_fieldFocusNode?.hasFocus != true ||
        widget.selectedVehicleId == null ||
        controller == null ||
        controller.text.isEmpty) {
      return;
    }
    controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: controller.text.length,
    );
  }

  void _handleVehicleSelected(Vehicle vehicle) {
    _debounceTimer?.cancel();
    setState(() => _searching = false);
    widget.onChanged(vehicle);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _fieldFocusNode?.removeListener(_handleFocusChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedVehicle = widget.vehicles
        .where((vehicle) => vehicle.id == widget.selectedVehicleId)
        .firstOrNull;

    return Autocomplete<Vehicle>(
      displayStringForOption: _vehicleLabel,
      initialValue: TextEditingValue(
        text: selectedVehicle == null ? '' : _vehicleLabel(selectedVehicle),
      ),
      optionsBuilder: _optionsBuilder,
      onSelected: _handleVehicleSelected,
      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
        _fieldController = controller;
        if (_fieldFocusNode != focusNode) {
          _fieldFocusNode?.removeListener(_handleFocusChange);
          _fieldFocusNode = focusNode;
          focusNode.addListener(_handleFocusChange);
        }
        return TextField(
          controller: controller,
          focusNode: focusNode,
          onChanged: _handleQueryChanged,
          onTap: _handleFocusChange,
          onSubmitted: (_) => onFieldSubmitted(),
          decoration: registryInputDecoration(
            hintText: 'Type a vehicle name or number plate',
            prefixIcon: const Icon(
              Icons.directions_car_filled_outlined,
              size: 19,
              color: registryDialogGreen,
            ),
            suffixIcon: _searching
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : const Icon(Icons.search_rounded, size: 19),
          ),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        final matches = options.toList();
        return Align(
          alignment: Alignment.topLeft,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) => Opacity(
              opacity: value,
              child: Transform.translate(
                offset: Offset(0, (1 - value) * 5),
                child: child,
              ),
            ),
            child: Material(
              elevation: 8,
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  shrinkWrap: true,
                  itemCount: matches.length,
                  itemBuilder: (context, index) {
                    final vehicle = matches[index];
                    final highlighted =
                        AutocompleteHighlightedOption.of(context) == index;
                    return ListTile(
                      key: ValueKey(vehicle.id),
                      dense: true,
                      selected: highlighted,
                      selectedTileColor: registryDialogPanel,
                      title: Text(
                        vehicle.vehicleName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: registryDialogInk,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '${vehicle.numberPlate} · ${vehicle.manufacturer} ${vehicle.model}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => onSelected(vehicle),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
