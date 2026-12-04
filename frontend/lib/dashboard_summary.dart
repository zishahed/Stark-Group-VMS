import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'main.dart' show accent, forest, ink;

const _summaryMuted = Color(0xFF68736D);
const _summaryBorder = Color(0xFFE9E6E0);

class DashboardSummaryScreen extends StatefulWidget {
  final ApiClient api;

  const DashboardSummaryScreen({super.key, required this.api});

  @override
  State<DashboardSummaryScreen> createState() => _DashboardSummaryScreenState();
}

class _DashboardSummaryScreenState extends State<DashboardSummaryScreen> {
  DashboardSummary? _summary;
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
      final summary = await widget.api.getDashboardSummary();
      if (!mounted) return;
      setState(() {
        _summary = summary;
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
    final summary = _summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null && summary != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F0),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFF2C7C4)),
            ),
            child: Text(
              'Could not refresh dashboard summary: $_error',
              style: const TextStyle(color: Color(0xFF9D253D), fontSize: 12),
            ),
          ),
        if (_loading && summary == null)
          const Expanded(
            child: Center(child: CircularProgressIndicator(color: forest)),
          )
        else if (_error != null && summary == null)
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: accent,
                    size: 32,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Unable to load dashboard summary: $_error',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _summaryMuted),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  ),
                ],
              ),
            ),
          )
        else
          Expanded(
            child: LayoutBuilder(
              builder: (context, _) {
                final data = summary!;
                const gap = 16.0;
                const panelPadding = 16.0;
                return SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(panelPadding),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: _summaryBorder),
                      boxShadow: [
                        BoxShadow(
                          color: ink.withValues(alpha: .05),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Fleet dashboard',
                                style: TextStyle(
                                  color: ink,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Refresh dashboard summary',
                              onPressed: _loading ? null : _load,
                              icon: const Icon(Icons.refresh_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        GridView.count(
                          crossAxisCount: 2,
                          crossAxisSpacing: gap,
                          mainAxisSpacing: gap,
                          mainAxisExtent: 300,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          children: [
                            _OverviewCard(
                              title: 'Vehicles',
                              icon: Icons.directions_car_filled_rounded,
                              artwork: Icons.airport_shuttle_rounded,
                              color: const Color(0xFF4F9AF3),
                              lightColor: const Color(0xFFF2F7FF),
                              total: data.vehicles.total,
                              badge: '${data.vehicles.active} Active',
                              metrics: [
                                _Metric('Active', data.vehicles.active),
                                _Metric(
                                  'In maintenance',
                                  data.vehicles.maintenance,
                                ),
                                _Metric('Inactive', data.vehicles.inactive),
                                _Metric('Assigned', data.vehicles.assigned),
                                _Metric('Unassigned', data.vehicles.unassigned),
                              ],
                            ),
                            _OverviewCard(
                              title: 'Drivers',
                              icon: Icons.people_alt_rounded,
                              artwork: Icons.badge_rounded,
                              color: const Color(0xFF48AE58),
                              lightColor: const Color(0xFFF1FAF0),
                              total: data.drivers.total,
                              badge: '${data.drivers.available} Available',
                              metrics: [
                                _Metric('Assigned', data.drivers.assigned),
                                _Metric('Available', data.drivers.available),
                                _Metric('On leave', data.drivers.onLeave),
                              ],
                            ),
                            _OverviewCard(
                              title: 'Documents',
                              icon: Icons.description_rounded,
                              artwork: Icons.fact_check_rounded,
                              color: const Color(0xFFE3A234),
                              lightColor: const Color(0xFFFFF8E9),
                              total: data.documents.total,
                              badge: '${data.documents.valid} Valid',
                              metrics: [
                                _Metric('Valid', data.documents.valid),
                                _Metric(
                                  'Expiring soon',
                                  data.documents.expiringSoon,
                                ),
                                _Metric('Expired', data.documents.expired),
                                _Metric(
                                  'No expiry tracking',
                                  data.documents.notApplicable,
                                ),
                              ],
                            ),
                            _OverviewCard(
                              title: 'Maintenance',
                              icon: Icons.handyman_rounded,
                              artwork: Icons.event_available_rounded,
                              color: const Color(0xFFF28A3C),
                              lightColor: const Color(0xFFFFF5ED),
                              metrics: [
                                _Metric(
                                  'In progress',
                                  data.maintenance.inProgress,
                                ),
                                _Metric(
                                  'Completed this month',
                                  data.maintenance.completedThisMonth,
                                ),
                                _Metric(
                                  'Scheduled',
                                  data.maintenance.scheduled,
                                ),
                                _Metric(
                                  'Monthly cost',
                                  _formatCost(
                                    data.maintenance.currency,
                                    data.maintenance.monthlyCost,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        if (_loading && summary != null) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(minHeight: 2, color: forest),
        ],
      ],
    );
  }
}

class _OverviewCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final IconData artwork;
  final Color color;
  final Color lightColor;
  final int? total;
  final String? badge;
  final List<_Metric> metrics;

  const _OverviewCard({
    required this.title,
    required this.icon,
    required this.artwork,
    required this.color,
    required this.lightColor,
    required this.metrics,
    this.total,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: .10),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [lightColor, Colors.white, Colors.white],
                  ),
                  border: Border.all(color: _summaryBorder),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 86,
              child: CustomPaint(painter: _OverviewWavePainter(color: color)),
            ),
            Positioned(
              left: 14,
              bottom: -19,
              child: Icon(
                artwork,
                size: 120,
                color: color.withValues(alpha: .20),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(19, 22, 18, 18),
              child: Row(
                children: [
                  Expanded(
                    flex: 48,
                    child: _OverviewTotal(
                      title: title,
                      icon: icon,
                      color: color,
                      total: total,
                      badge: badge,
                    ),
                  ),
                  Container(
                    width: 1,
                    margin: const EdgeInsets.symmetric(vertical: 13),
                    color: color.withValues(alpha: .12),
                  ),
                  Expanded(
                    flex: 52,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 17),
                      child: _OverviewMetrics(metrics: metrics, color: color),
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

class _OverviewTotal extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final int? total;
  final String? badge;

  const _OverviewTotal({
    required this.title,
    required this.icon,
    required this.color,
    this.total,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: .24),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        if (total != null) ...[
          const SizedBox(height: 22),
          const Text(
            'Total',
            style: TextStyle(color: _summaryMuted, fontSize: 14),
          ),
          Text(
            '$total',
            style: const TextStyle(
              color: ink,
              fontSize: 54,
              height: 1.05,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
        if (badge != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFE4F4E5),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFF279843),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    badge!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF245E31),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _OverviewMetrics extends StatelessWidget {
  final List<_Metric> metrics;
  final Color color;

  const _OverviewMetrics({required this.metrics, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var index = 0; index < metrics.length; index++) ...[
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    metrics[index].label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _summaryMuted,
                      fontSize: 13,
                      height: 1.2,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    metrics[index].value.toString(),
                    maxLines: 2,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (index != metrics.length - 1)
            Container(height: 1, color: color.withValues(alpha: .11)),
        ],
      ],
    );
  }
}

class _OverviewWavePainter extends CustomPainter {
  final Color color;

  const _OverviewWavePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final firstWave = Path()
      ..moveTo(0, size.height * .64)
      ..cubicTo(
        size.width * .20,
        size.height * .23,
        size.width * .36,
        size.height * .97,
        size.width * .57,
        size.height * .58,
      )
      ..cubicTo(
        size.width * .75,
        size.height * .25,
        size.width * .86,
        size.height * .30,
        size.width,
        size.height * .10,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(firstWave, Paint()..color = color.withValues(alpha: .055));

    final secondWave = Path()
      ..moveTo(0, size.height * .78)
      ..cubicTo(
        size.width * .24,
        size.height * .50,
        size.width * .34,
        size.height * .85,
        size.width * .56,
        size.height * .72,
      )
      ..cubicTo(
        size.width * .78,
        size.height * .58,
        size.width * .86,
        size.height * .80,
        size.width,
        size.height * .48,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(secondWave, Paint()..color = color.withValues(alpha: .08));
  }

  @override
  bool shouldRepaint(_OverviewWavePainter oldDelegate) =>
      oldDelegate.color != color;
}

String _formatCost(String currency, String value) {
  final parts = value.split('.');
  final integer = parts.first;
  final grouped = integer.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => ',',
  );
  final fraction = parts.length > 1
      ? parts[1].replaceFirst(RegExp(r'0+$'), '')
      : '';
  return '$currency $grouped${fraction.isEmpty ? '' : '.$fraction'}';
}

class _Metric {
  final String label;
  final Object value;

  const _Metric(this.label, this.value);
}
