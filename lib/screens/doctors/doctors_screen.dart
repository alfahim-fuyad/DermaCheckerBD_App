/// Find Nearby Doctors — the website's /doctors/ page: "Use my location" or
/// manual geocode search, radius + dermatologists-only controls, OSM map
/// (same OpenStreetMap data as the site), results list with distance /
/// badges / directions. Uses POST /api/doctors/search|geocode (server-side
/// Geoapify key — never exposed to the app).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/i18n/app_i18n.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../models/app_models.dart';
import '../../providers/providers.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/result_widgets.dart';
import '../../widgets/dc_inputs.dart';
import '../../widgets/app_chrome.dart';
import '../../widgets/app_drawer.dart';
import '../../navigation/app_router.dart';

class DoctorsScreen extends ConsumerStatefulWidget {
  const DoctorsScreen({super.key});

  @override
  ConsumerState<DoctorsScreen> createState() => _DoctorsScreenState();
}

class _DoctorsScreenState extends ConsumerState<DoctorsScreen> {
  final _search = TextEditingController();
  final _mapController = MapController();

  int _radius = 5;
  bool _dermOnly = false;
  bool _scanning = false;
  bool _notConfigured = false;
  String? _error;
  LatLng _center = const LatLng(kDhakaLat, kDhakaLon);
  DoctorSearchResult? _result;

  Future<void> _useMyLocation() async {
    setState(() {
      _scanning = true;
      _error = null;
    });
    try {
      var permission = await geo.Geolocator.checkPermission();
      if (permission == geo.LocationPermission.denied ||
          permission == geo.LocationPermission.deniedForever) {
        permission = await geo.Geolocator.requestPermission();
        if (permission == geo.LocationPermission.denied ||
            permission == geo.LocationPermission.deniedForever) {
          throw ApiException(statusCode: 400, message: 'Location permission is needed to find nearby services. Use the manual search instead.');
        }
      }
      final pos = await geo.Geolocator.getCurrentPosition(
        locationSettings: const geo.LocationSettings(
          accuracy: geo.LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
      await _searchCoords(pos.latitude, pos.longitude);
    } on geo.LocationServiceDisabledException {
      setState(() {
        _scanning = false;
        _error = 'Location services are disabled. Use the manual search instead.';
      });
    } on ApiException catch (e) {
      setState(() {
        _scanning = false;
        _error = e.userMessage;
      });
    } catch (_) {
      setState(() {
        _scanning = false;
        _error = T.of(context, 'doc.scan_failed',
            'Nearby doctors could not be found right now. Please check your internet and try again.');
      });
    }
  }

  Future<void> _manualSearch() async {
    final q = _search.text.trim();
    if (q.isEmpty) {
      setState(() => _error = 'Type a city or area (e.g. Dhaka, Chittagong).');
      return;
    }
    setState(() {
      _scanning = true;
      _error = null;
    });
    try {
      final matches = await ref.read(doctorsServiceProvider).geocode(q);
      if (matches.isEmpty) {
        setState(() {
          _scanning = false;
          _error = 'No matching place found. Try another city or area.';
        });
        return;
      }
      final m = matches.first;
      await _searchCoords(m.latitude, m.longitude);
    } on ApiException catch (e) {
      setState(() {
        _scanning = false;
        _error = e.userMessage;
        _notConfigured = e.code == 'not_configured';
      });
    }
  }

  Future<void> _searchCoords(double lat, double lon) async {
    try {
      final result = await ref.read(doctorsServiceProvider).search(
            latitude: lat,
            longitude: lon,
            radiusKm: _radius,
            dermatologistsOnly: _dermOnly,
          );
      setState(() {
        _center = LatLng(lat, lon);
        _result = result;
        _scanning = false;
        _notConfigured = false;
      });
      _mapController.move(_center, 13);
    } on ApiException catch (e) {
      setState(() {
        _scanning = false;
        _error = e.userMessage;
        _notConfigured = e.code == 'not_configured';
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    String t(String k, String v) => T.of(context, k, v);
    return Scaffold(
      drawer: AppDrawer(current: Routes.doctors),
      appBar: AppBar(
        leading: const DcBackLeading(),
        title: Text(t('docs.title', 'Find nearby dermatologists & hospitals')),
        actions: const [DcMenuButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppBadge(
            label: t('docs.eyebrow', 'Nearby medical services'),
            icon: Icons.location_on_outlined,
          ),
          const SizedBox(height: 12),
          Text(
            t('docs.title', 'Find nearby dermatologists & hospitals'),
            style: DcType.h1(),
          ),
          const SizedBox(height: 6),
          Text(
            t('app.docs.sub',
                'Searches OpenStreetMap data via the backend (Geoapify). A listing is not a recommendation — always call ahead.'),
            style: DcType.small(),
          ),
          const SizedBox(height: 16),
          if (_notConfigured)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: MedicalDisclaimer(
                text: t('docs.not_configured_body',
                    'The Geoapify API key is not configured on the backend, so search is disabled. Configure GEOAPIFY_API_KEY to enable this feature.'),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: DcColors.dangerSoft,
                  borderRadius: BorderRadius.circular(DcRadii.md),
                ),
                child: Text(_error!,
                    style: DcType.small(color: const Color(0xFFB91C1C))),
              ),
            ),

          // Controls.
          AppCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DcButton.primary(
                        label: _scanning
                            ? t('docs.scanning', 'Scanning…')
                            : t('docs.use_my_location', 'Use my location'),
                        icon: Icons.my_location_outlined,
                        onPressed: _scanning ? null : _useMyLocation,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DcTextField(
                  controller: _search,
                  hint: t('docs.manual_search_ph',
                      'Or type a city / area (e.g. Dhaka, Chittagong)'),
                  onFieldSubmitted: (_) => _manualSearch(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: _radius,
                        decoration: InputDecoration(
                            labelText: t('docs.radius_label', 'Radius')),
                        items: [
                          for (final r in kDoctorRadiusChoices)
                            DropdownMenuItem(
                                value: r, child: Text('$r km')),
                        ],
                        onChanged: (v) =>
                            setState(() => _radius = v ?? 5),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Row(
                        children: [
                          Switch(
                            value: _dermOnly,
                            onChanged: (v) =>
                                setState(() => _dermOnly = v),
                          ),
                          Expanded(
                            child: Text(
                              t('docs.dermatologist_only',
                                  'Dermatologists only'),
                              style: DcType.xs(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: DcButton.outline(
                    label: _scanning
                        ? t('docs.geocoding', 'Searching…')
                        : t('docs.search', 'Search'),
                    icon: Icons.search_rounded,
                    onPressed: _scanning ? null : _manualSearch,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Map (OSM tiles — same data as the website's MapLibre).
          SizedBox(
            height: 300,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(DcRadii.md),
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _center,
                      initialZoom: kDhakaZoom,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.dermacheckerbd.app',
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _center,
                            width: 40,
                            height: 40,
                            child: Container(
                              decoration: BoxDecoration(
                                color: DcColors.secondary,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 3),
                              ),
                              child: const Icon(Icons.person_pin_circle,
                                  color: Colors.white, size: 22),
                            ),
                          ),
                          for (final f in result?.facilities ?? const [])
                            Marker(
                              point: LatLng(f.latitude, f.longitude),
                              width: 34,
                              height: 34,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: f.isDermatologist
                                      ? DcColors.accent
                                      : DcColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: Colors.white, width: 2),
                                ),
                                child: Icon(
                                  f.isDermatologist
                                      ? Icons.medical_services_outlined
                                      : f.isHospital
                                          ? Icons.local_hospital_outlined
                                          : Icons.health_and_safety_outlined,
                                  color: Colors.white,
                                  size: 17,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  if (_scanning)
                    Container(
                      color: const Color(0x8C0F172A),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.radar_rounded,
                                color: DcColors.primary, size: 40),
                            const SizedBox(height: 10),
                            Text(
                              t('app.docs.scanning_map',
                                  'Scanning nearby services…'),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Map data: © OpenStreetMap contributors',
              style: DcType.xs(size: 10.5, color: DcColors.textLight),
            ),
          ),
          const SizedBox(height: 16),

          // Results.
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${t('docs.results', 'Results')}'
                        '${result != null ? ' · ${result.facilities.length}' : ''}',
                        style: DcType.h5(),
                      ),
                    ),
                    if (result != null && result.cached)
                      AppBadge(label: 'cached'),
                  ],
                ),
                const SizedBox(height: 10),
                if (result == null)
                  Text(
                    t('docs.no_search',
                        'Run a search to see nearby hospitals and clinics.'),
                    style: DcType.small(),
                  )
                else if (result.facilities.isEmpty)
                  Text(
                    t('app.docs.none_found',
                        'No facilities found in this radius. Try a bigger radius.'),
                    style: DcType.small(),
                  )
                else
                  for (var i = 0; i < result.facilities.length; i++)
                    _FacilityRow(
                      index: i + 1,
                      facility: result.facilities[i],
                    ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MedicalDisclaimer(
            text: t('docs.disclaimer',
                'A hospital listing does not confirm dermatology services — always call ahead to confirm.'),
          ),
        ],
      ),
    );
  }
}

class _FacilityRow extends StatelessWidget {
  const _FacilityRow({required this.index, required this.facility});

  final int index;
  final DoctorFacility facility;

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final f = facility;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: f.isDermatologist ? DcColors.accent : DcColors.primary,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  '$index',
                  style: DcType.xs(color: Colors.white, weight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  f.name,
                  style: DcType.body(size: 14, weight: FontWeight.w700),
                ),
              ),
              Text(
                Fmt.distance(f.distanceM),
                style: DcType.xs(color: DcColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(f.address, style: DcType.xs()),
          const SizedBox(height: 6),
          Row(
            children: [
              _typeBadge(t('docs.type.dermatologist', 'Dermatologist'),
                  DcColors.accent, f.isDermatologist),
              const SizedBox(width: 6),
              _typeBadge(t('docs.type.hospital', 'Hospital'),
                  DcColors.secondary, f.isHospital),
              const SizedBox(width: 6),
              _typeBadge(
                  t('docs.type.clinic', 'Clinic'), DcColors.primary, f.isClinic),
              const Spacer(),
              if (f.directionsUrl.isNotEmpty)
                TextButton.icon(
                  onPressed: () => launchUrl(
                    Uri.parse(f.directionsUrl),
                    mode: LaunchMode.externalApplication,
                  ),
                  icon: const Icon(Icons.directions_outlined, size: 16),
                  label: Text(t('app.docs.directions', 'Directions')),
                  style: TextButton.styleFrom(
                    foregroundColor: DcColors.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
          if (!f.isDermatologist)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                t('docs.confirm_specialty',
                    'Confirm dermatology services by phone.'),
                style: DcType.xs(
                    size: 10.5,
                    color: DcColors.textLight,
                    weight: FontWeight.w400).copyWith(fontStyle: FontStyle.italic),
              ),
            ),
          const Divider(height: 16),
        ],
      ),
    );
  }

  Widget _typeBadge(String label, Color color, bool show) {
    if (!show) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: DcType.xs(color: color, weight: FontWeight.w700, size: 10.5),
      ),
    );
  }
}
