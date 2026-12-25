import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import '../../constants/community_areas.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../main_navigation_screen.dart';

class LocationPermissionScreen extends StatefulWidget {
  /// With [editing], the member is changing their area from settings: the
  /// screen pops back instead of opening the app, and leaves area alerts as
  /// they are.
  final bool editing;

  const LocationPermissionScreen({super.key, this.editing = false});

  @override
  State<LocationPermissionScreen> createState() =>
      _LocationPermissionScreenState();
}

class _LocationPermissionScreenState extends State<LocationPermissionScreen> {
  static const _alertRadiusOptionsKm = [1.0, 3.0, 5.0, 10.0];

  CommunityArea? _selectedArea;
  bool _isLoading = false;
  String? _locationError;
  bool _areaAlertsEnabled = true;
  double _alertRadiusKm = 5;

  void _saveArea(double latitude, double longitude, String label) {
    final appState = AppState();
    appState.updateCurrentUserArea(
      latitude: latitude,
      longitude: longitude,
      label: label,
    );
    if (widget.editing) {
      // updateCurrentUserArea already moved an existing alert to the new area.
      Navigator.pop(context, true);
      return;
    }
    // Centred on the area just saved.
    appState.updateAreaAlertSubscription(
      enabled: _areaAlertsEnabled,
      radiusKm: _alertRadiusKm,
      categories: const [],
    );
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
      (route) => false,
    );
  }

  Future<void> _useCurrentLocation() async {
    setState(() {
      _isLoading = true;
      _locationError = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        setState(() => _locationError = 'กรุณาเปิดบริการตำแหน่งของอุปกรณ์');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(
          () => _locationError =
              'ไม่ได้รับอนุญาตให้ใช้ตำแหน่ง เลือกพื้นที่เองได้',
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      _saveArea(position.latitude, position.longitude, 'ตำแหน่งปัจจุบัน');
    } on LocationServiceDisabledException {
      if (mounted) {
        setState(() => _locationError = 'กรุณาเปิดบริการตำแหน่งของอุปกรณ์');
      }
    } on PermissionDeniedException {
      if (mounted) {
        setState(
          () => _locationError =
              'ไม่ได้รับอนุญาตให้ใช้ตำแหน่ง เลือกพื้นที่เองได้',
        );
      }
    } on PermissionDefinitionsNotFoundException {
      if (mounted) {
        setState(
          () => _locationError = 'ยังไม่ได้ตั้งค่าการขอสิทธิ์ตำแหน่งของแอป',
        );
      }
    } on TimeoutException {
      if (mounted) {
        setState(
          () => _locationError = 'ค้นหาตำแหน่งไม่สำเร็จ กรุณาลองอีกครั้ง',
        );
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _locationError = error.message ?? 'ไม่สามารถอ่านตำแหน่งได้',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildAreaAlertChoice() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              key: const ValueKey('setup-area-alerts'),
              value: _areaAlertsEnabled,
              onChanged: (value) => setState(() => _areaAlertsEnabled = value),
              title: const Text('แจ้งเตือนเมื่อมีประกาศใหม่ในพื้นที่'),
              subtitle: const Text(
                'เปลี่ยนได้ภายหลังที่ โปรไฟล์ > แจ้งเตือนในพื้นที่',
              ),
            ),
            if (_areaAlertsEnabled)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final km in _alertRadiusOptionsKm)
                      ChoiceChip(
                        label: Text('${km.toStringAsFixed(0)} กม.'),
                        selected: _alertRadiusKm == km,
                        onSelected: (_) => setState(() => _alertRadiusKm = km),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.editing ? 'เปลี่ยนพื้นที่ของคุณ' : 'ตั้งค่าพื้นที่ของคุณ',
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'เลือกพื้นที่เพื่อดูประกาศใกล้คุณ',
              style: TextStyle(
                fontSize: AppFont.heading,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'ตำแหน่งที่ใช้ในโปรไฟล์เป็นข้อมูลส่วนตัว ผู้ซื้อจะเห็นตำแหน่งประกาศแบบประมาณเท่านั้น.',
              style: TextStyle(color: AppColors.graySecondary, height: 1.4),
            ),
            if (!widget.editing) ...[
              const SizedBox(height: 12),
              _buildAreaAlertChoice(),
            ],
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _isLoading ? null : _useCurrentLocation,
              icon: _isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
              label: Text(
                _isLoading ? 'กำลังค้นหาตำแหน่ง...' : 'ใช้ตำแหน่งปัจจุบัน',
              ),
            ),
            if (_locationError != null) ...[
              const SizedBox(height: 8),
              Text(
                _locationError!,
                style: const TextStyle(
                  color: AppColors.error,
                  fontSize: AppFont.tiny,
                ),
              ),
            ],
            const SizedBox(height: 20),
            const Text(
              'หรือตั้งพื้นที่เอง (ตัวอย่าง: จันทบุรี)',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            RadioGroup<CommunityArea>(
              groupValue: _selectedArea,
              onChanged: (value) => setState(() => _selectedArea = value),
              child: Column(
                children: kDemoCommunityAreas
                    .map(
                      (area) => RadioListTile<CommunityArea>(
                        value: area,
                        title: Text(area.label),
                        activeColor: AppColors.oceanBlue,
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _selectedArea == null
                    ? null
                    : () => _saveArea(
                        _selectedArea!.location.lat,
                        _selectedArea!.location.lng,
                        _selectedArea!.label,
                      ),
                child: const Text('บันทึกพื้นที่'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
