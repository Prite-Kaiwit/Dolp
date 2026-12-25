import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constants/categories.dart';
import '../../constants/shop_limits.dart';
import '../../models/geo_location.dart';
import '../../models/shop_profile.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/avatar_image.dart';
import '../../utils/photo_picker.dart';
import '../../utils/shop_hours.dart';
import '../../utils/shop_validation.dart';
import '../../utils/thai_time.dart';
import '../../widgets/location_picker.dart';
import '../../widgets/opening_hours_editor.dart';
import '../../widgets/shop_front_card.dart';
import '../../widgets/shop_visuals.dart';
import '../../widgets/app_parts.dart';

enum ShopSetupMode { register, convert, edit }

enum ShopSetupStep { info, location, hours }

/// Opens a shop in three short steps, or edits one part of an open shop.
class ShopSetupScreen extends StatefulWidget {
  final ShopSetupMode mode;
  final ShopProfile? initial;

  /// The part to change in [ShopSetupMode.edit]; other modes show them all.
  final ShopSetupStep editStep;

  /// Gets the finished shop and, when one was picked, its photo as a data URI.
  final void Function(ShopProfile shop, String? photo)? onSubmitted;

  /// Text of the last button, when it should say what comes next.
  final String? submitLabel;
  final AvatarPicker? pickAvatar;

  /// Source of "now" for the preview; defaults to [DateTime.now].
  final DateTime Function()? clock;

  const ShopSetupScreen({
    super.key,
    required this.mode,
    this.initial,
    this.editStep = ShopSetupStep.info,
    this.onSubmitted,
    this.submitLabel,
    this.pickAvatar,
    this.clock,
  });

  @override
  State<ShopSetupScreen> createState() => _ShopSetupScreenState();
}

class _ShopSetupScreenState extends State<ShopSetupScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late List<String> _categories;
  late OpeningHours _hours;
  GeoLocation? _location;
  String _locationLabel = '';
  String? _photo;
  String? _error;
  late ShopSetupStep _step;

  bool get _isEdit => widget.mode == ShopSetupMode.edit;
  bool get _isLastStep => _isEdit || _step == ShopSetupStep.hours;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _step = _isEdit ? widget.editStep : ShopSetupStep.info;
    _nameController = TextEditingController(text: initial?.shopName ?? '');
    _descriptionController = TextEditingController(
      text: initial?.description ?? '',
    );
    _categories = List.of(initial?.categories ?? const []);
    _hours = initial?.openingHours ?? const OpeningHours();
    _location = initial?.location;
    _locationLabel = initial?.locationLabel ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  /// Applies an answer and clears an error it may have fixed.
  void _change([VoidCallback? change]) => setState(() {
    change?.call();
    _error = null;
  });

  String? get _stepError => switch (_step) {
    ShopSetupStep.info => validateShopInfo(
      name: _nameController.text,
      description: _descriptionController.text,
      categories: _categories,
    ),
    ShopSetupStep.location =>
      _location == null
          ? 'กรุณาเลือกที่ตั้งร้านบนแผนที่'
          : validateShopLocationLabel(_locationLabel),
    ShopSetupStep.hours => validateOpeningHours(_hours),
  };

  void _next() {
    final error = _stepError;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    FocusScope.of(context).unfocus();
    if (_isLastStep) {
      _submit();
    } else {
      _change(() => _step = ShopSetupStep.values[_step.index + 1]);
    }
  }

  void _previous() =>
      _change(() => _step = ShopSetupStep.values[_step.index - 1]);

  void _submit() {
    final profile = ShopProfile(
      shopName: _nameController.text.trim(),
      description: _descriptionController.text.trim(),
      categories: List.of(_categories),
      location: _location!,
      locationLabel: _locationLabel,
      openingHours: _hours,
    );
    if (widget.mode != ShopSetupMode.register) {
      final state = AppState();
      final photo = _photo;
      final error =
          (widget.mode == ShopSetupMode.convert
              ? state.convertCurrentUserToShop(profile)
              : state.updateShopProfile(profile)) ??
          (photo == null
              ? null
              : state.updateCurrentUserProfile(
                  name: state.currentUser.name,
                  avatarUrl: photo,
                ));
      if (error != null) {
        setState(() => _error = error);
        return;
      }
    }
    widget.onSubmitted?.call(profile, _photo);
    if (widget.mode != ShopSetupMode.register) Navigator.pop(context);
  }

  Future<void> _pickPhoto() async {
    try {
      final bytes = await askForAvatarPhoto(context, pick: widget.pickAvatar);
      if (!mounted || bytes == null) return;
      final photo = avatarDataUri(bytes);
      if (photo.length > AppStateAuth.maxAvatarDataUriLength) {
        setState(() => _error = 'รูปใหญ่เกินไป กรุณาเลือกรูปอื่น');
        return;
      }
      _change(() => _photo = photo);
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = 'เลือกรูปไม่สำเร็จ: ${error.message ?? error.code}',
      );
    }
  }

  void _toggleCategory(String category, bool selected) => _change(() {
    if (!selected) {
      _categories.remove(category);
    } else if (_categories.length < kMaxShopCategories) {
      _categories.add(category);
    }
  });

  String get _title => switch ((_isEdit, _step)) {
    (false, _) => 'เปิดร้านค้า',
    (true, ShopSetupStep.info) => 'ชื่อ รูป และคำอธิบาย',
    (true, ShopSetupStep.location) => 'ที่ตั้งร้าน',
    (true, ShopSetupStep.hours) => 'เวลาเปิดร้าน',
  };

  String get _submitLabel {
    if (_isEdit) return 'บันทึก';
    if (!_isLastStep) return 'ต่อไป';
    return widget.submitLabel ?? 'เปิดร้าน';
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return PopScope(
      canPop: _isEdit || _step == ShopSetupStep.info,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _previous();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_title),
          actions: [
            if (!_isEdit)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  // The bar has one line for the title and this.
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.2,
                    child: Text(
                      'ขั้นที่ ${_step.index + 1} จาก 3',
                      style: const TextStyle(
                        fontSize: AppFont.small,
                        color: AppColors.graySecondary,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: SingleChildScrollView(
          // A new step starts from the top.
          key: ValueKey(_step),
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_isEdit) ...[_progress(), const SizedBox(height: 20)],
              ...switch (_step) {
                ShopSetupStep.info => _infoStep(),
                ShopSetupStep.location => _locationStep(),
                ShopSetupStep.hours => _hoursStep(),
              },
            ],
          ),
        ),
        bottomNavigationBar: BottomActionBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      error,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ),
                ),
              FilledButton(
                key: const ValueKey('shop-setup-submit'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: _next,
                child: Text(_submitLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _progress() => ExcludeSemantics(
    child: Row(
      children: [
        for (final step in ShopSetupStep.values) ...[
          if (step.index > 0) const SizedBox(width: 6),
          Expanded(
            child: Container(
              height: 5,
              decoration: BoxDecoration(
                color: step.index <= _step.index
                    ? AppColors.oceanBlue
                    : AppColors.grayLine,
                borderRadius: BorderRadius.circular(AppRadius.small),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _question(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: AppFont.title,
        height: 1.3,
        fontWeight: FontWeight.bold,
      ),
    ),
  );

  List<Widget> _infoStep() {
    // A member turning their account into a shop keeps their photo.
    final photo =
        _photo ??
        (widget.mode == ShopSetupMode.register
            ? ''
            : AppState().currentUser.avatarUrl);
    return [
      if (!_isEdit) _question('ร้านของคุณชื่ออะไร'),
      Row(
        children: [
          ShopAvatar(avatarUrl: photo, size: 78, open: true),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: _pickPhoto,
                  child: Text(
                    ShopAvatar.hasPhoto(photo)
                        ? 'เปลี่ยนรูปร้าน'
                        : 'เพิ่มรูปร้าน',
                  ),
                ),
                Text(
                  _isEdit
                      ? 'ใช้เป็นรูปโปรไฟล์ในแชทด้วย'
                      : 'ใส่ทีหลังได้ ใช้เป็นรูปโปรไฟล์ในแชทด้วย',
                  style: const TextStyle(
                    fontSize: AppFont.small,
                    color: AppColors.graySecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      TextField(
        key: const ValueKey('shop-name'),
        controller: _nameController,
        maxLength: kMaxShopNameLength,
        onChanged: (_) => _change(),
        decoration: const InputDecoration(labelText: 'ชื่อร้าน'),
      ),
      const SizedBox(height: 12),
      TextField(
        key: const ValueKey('shop-description'),
        controller: _descriptionController,
        maxLength: kMaxShopDescriptionLength,
        maxLines: 3,
        onChanged: (_) => _change(),
        decoration: const InputDecoration(
          labelText: 'คำอธิบายร้าน (ไม่บังคับ)',
          alignLabelWithHint: true,
        ),
      ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'ร้านขายอะไรบ้าง',
              style: TextStyle(
                fontSize: AppFont.strong,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'เลือกแล้ว ${_categories.length} จาก $kMaxShopCategories',
              style: const TextStyle(
                fontSize: AppFont.small,
                color: AppColors.graySecondary,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final category in kListingCategories)
            FilterChip(
              label: Text(category),
              selected: _categories.contains(category),
              onSelected: (selected) => _toggleCategory(category, selected),
            ),
        ],
      ),
    ];
  }

  List<Widget> _locationStep() => [
    if (!_isEdit) _question('ร้านอยู่ตรงไหน'),
    const Text(
      'ลูกค้าจะเห็นที่ตั้งร้านบนแผนที่',
      style: TextStyle(color: AppColors.graySecondary),
    ),
    const SizedBox(height: 14),
    LocationPicker(
      title: 'ที่ตั้งร้าน',
      locationLabelTitle: 'ย่านที่ตั้งร้าน',
      showExactAddressField: false,
      showPrivacyNotice: false,
      initialLocation: _location,
      initialLocationLabel: _locationLabel,
      onChanged: (selection) => _change(() {
        _location = selection.exactLocation;
        _locationLabel = selection.locationLabel;
      }),
    ),
  ];

  List<Widget> _hoursStep() {
    final now = toThaiTime((widget.clock ?? DateTime.now)());
    return [
      if (!_isEdit) _question('ร้านเปิดตอนไหนบ้าง'),
      OpeningHoursEditor(
        initial: _hours,
        onChanged: (hours) => _change(() => _hours = hours),
      ),
      const SizedBox(height: 18),
      const Text(
        'ลูกค้าจะเห็นร้านคุณแบบนี้',
        style: TextStyle(
          fontSize: AppFont.small,
          color: AppColors.graySecondary,
        ),
      ),
      const SizedBox(height: 8),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.aquaPale,
          borderRadius: BorderRadius.circular(AppRadius.large),
        ),
        child: ShopFrontCard(
          name: _nameController.text.trim(),
          status: shopHoursStatus(_hours, now),
          place: _locationLabel,
          goods: widget.mode == ShopSetupMode.register
              ? const []
              : AppState().activeListingsOf(AppState().currentUser.id),
        ),
      ),
    ];
  }
}
