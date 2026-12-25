import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/geo_location.dart';
import '../models/shop_profile.dart';
import '../models/user.dart';
import '../theme/app_theme.dart';
import '../utils/avatar_image.dart';
import '../utils/shop_hours.dart';
import 'onboarding_visuals.dart';
import 'osm_tile_layer.dart';

/// Sign color above the awning: blue while the shop is open, slate when not.
Color shopSignColor({required bool open}) =>
    open ? AppColors.oceanBlue : AppColors.shopClosed;

/// Color of the opening-hours text for [state].
Color shopStatusColor(ShopOpenState state) => switch (state) {
  ShopOpenState.open => AppColors.success,
  ShopOpenState.closingSoon => AppColors.warning,
  ShopOpenState.closed => AppColors.deepNavy,
};

/// Striped shop awning. Its color says whether the shop is open; the text
/// next to it always says so in words too.
class ShopAwning extends StatelessWidget {
  final bool open;
  final double height;

  /// Odd, so both ends finish on the solid color.
  final int stripes;

  const ShopAwning({
    super.key,
    required this.open,
    required this.height,
    this.stripes = 9,
  });

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _AwningPainter(
          solid: shopSignColor(open: open),
          pale: open ? AppColors.aquaPale : AppColors.grayLine,
          stripes: stripes,
        ),
      ),
    ),
  );
}

class _AwningPainter extends CustomPainter {
  final Color solid;
  final Color pale;
  final int stripes;

  const _AwningPainter({
    required this.solid,
    required this.pale,
    required this.stripes,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width / stripes;
    final radius = Radius.circular(width / 2);
    RRect stripe(int index) => RRect.fromRectAndCorners(
      Rect.fromLTWH(index * width, 0, width, size.height),
      bottomLeft: radius,
      bottomRight: radius,
    );
    final shadow = Paint()
      ..color = AppColors.deepNavy.withValues(alpha: 0.16)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    for (var i = 0; i < stripes; i++) {
      canvas.drawRRect(stripe(i).shift(const Offset(0, 2)), shadow);
    }
    for (var i = 0; i < stripes; i++) {
      canvas.drawRRect(stripe(i), Paint()..color = i.isEven ? solid : pale);
    }
  }

  @override
  bool shouldRepaint(_AwningPainter old) =>
      old.solid != solid || old.pale != pale || old.stripes != stripes;
}

/// The shop's photo, or a small shopfront when it has not picked one.
class ShopAvatar extends StatelessWidget {
  final String avatarUrl;
  final double size;
  final bool open;

  const ShopAvatar({
    super.key,
    required this.avatarUrl,
    required this.size,
    required this.open,
  });

  /// Whether [avatarUrl] is a photo someone picked.
  static bool hasPhoto(String avatarUrl) =>
      avatarUrl.isNotEmpty && avatarUrl != kStockAvatarUrl;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(size * 0.12),
        bottom: Radius.circular(size * 0.28),
      ),
      child: SizedBox.square(
        dimension: size,
        child: hasPhoto(avatarUrl)
            ? Image(
                image: avatarImage(avatarUrl),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _shopfront(),
              )
            : _shopfront(),
      ),
    );
  }

  Widget _shopfront() => ColoredBox(
    color: open ? AppColors.aquaPale : AppColors.grayLine,
    child: Column(
      children: [
        ShopAwning(open: open, height: size * 0.34, stripes: 5),
        Expanded(
          child: Center(
            child: Icon(
              Icons.storefront_rounded,
              size: size * 0.44,
              color: shopSignColor(open: open),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Today from midnight to midnight, with opening hours filled in and a marker
/// at the current time.
class ShopDayTimeline extends StatelessWidget {
  final OpeningHours hours;

  /// Already in Thailand time.
  final DateTime thaiTime;

  /// The owner closed the shop today, whatever its hours say.
  final bool closedByOwner;

  const ShopDayTimeline({
    super.key,
    required this.hours,
    required this.thaiTime,
    this.closedByOwner = false,
  });

  @override
  Widget build(BuildContext context) {
    final span = openSpanOn(hours, thaiTime.weekday);
    final today = hours.days[thaiTime.weekday];
    final open = !closedByOwner && hours.isOpenAt(thaiTime);
    final now = (thaiTime.hour * 60 + thaiTime.minute) / (24 * 60);
    const style = TextStyle(
      fontSize: AppFont.tiny,
      color: AppColors.graySecondary,
    );
    return ExcludeSemantics(
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: 18,
            child: CustomPaint(
              painter: _TimelinePainter(
                span: span,
                now: now,
                fill: open ? AppColors.success : AppColors.shopClosed,
              ),
            ),
          ),
          if (span != null && today != null)
            CustomMultiChildLayout(
              delegate: _HourLabelsDelegate(
                span,
                MediaQuery.textScalerOf(context).scale(18),
              ),
              children: [
                LayoutId(
                  id: 0,
                  child: Text(formatMinute(today.openMinute), style: style),
                ),
                LayoutId(
                  id: 1,
                  child: Text(
                    today.isOvernight
                        ? '${formatMinute(today.closeMinute)} พรุ่งนี้'
                        : formatMinute(today.closeMinute),
                    style: style,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _TimelinePainter extends CustomPainter {
  final (double, double)? span;
  final double now;
  final Color fill;

  const _TimelinePainter({
    required this.span,
    required this.now,
    required this.fill,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const thickness = 8.0;
    final y = size.height / 2;
    void bar(double from, double to, Color color) => canvas.drawRRect(
      RRect.fromLTRBR(
        from * size.width,
        y - thickness / 2,
        to * size.width,
        y + thickness / 2,
        const Radius.circular(thickness / 2),
      ),
      Paint()..color = color,
    );
    bar(0, 1, AppColors.grayLine);
    final span = this.span;
    if (span != null) bar(span.$1, span.$2, fill);
    final radius = size.height / 2;
    final center = Offset(
      (now * size.width).clamp(radius, size.width - radius),
      y,
    );
    canvas.drawCircle(center, radius, Paint()..color = AppColors.deepNavy);
    canvas.drawCircle(center, radius - 5, Paint()..color = AppColors.white);
  }

  @override
  bool shouldRepaint(_TimelinePainter old) =>
      old.span != span || old.now != now || old.fill != fill;
}

/// Centers each hour under its end of the bar, kept inside and apart.
class _HourLabelsDelegate extends MultiChildLayoutDelegate {
  final (double, double) span;
  final double height;

  _HourLabelsDelegate(this.span, this.height);

  @override
  Size getSize(BoxConstraints constraints) =>
      Size(constraints.maxWidth, height);

  @override
  void performLayout(Size size) {
    final loose = BoxConstraints(maxWidth: size.width / 2);
    final open = layoutChild(0, loose);
    final close = layoutChild(1, loose);
    var closeX = (span.$2 * size.width - close.width / 2)
        .clamp(0.0, size.width - close.width)
        .toDouble();
    final openX = (span.$1 * size.width - open.width / 2)
        .clamp(0.0, size.width - open.width)
        .toDouble();
    if (closeX < openX + open.width + 8) closeX = openX + open.width + 8;
    final overflow = closeX + close.width - size.width;
    final shift = overflow > 0 ? overflow : 0.0;
    positionChild(0, Offset(openX - shift, 0));
    positionChild(1, Offset(closeX - shift, 0));
  }

  @override
  bool shouldRelayout(_HourLabelsDelegate old) =>
      old.span != span || old.height != height;
}

/// A small still map with the shop's pin. It takes no drags, so the page
/// around it keeps scrolling.
class ShopLocationMap extends StatelessWidget {
  final GeoLocation location;

  const ShopLocationMap({super.key, required this.location});

  @override
  Widget build(BuildContext context) {
    final point = LatLng(location.lat, location.lng);
    const pin = MapPin(kind: MapPinKind.spot, size: 36);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.medium),
      child: SizedBox(
        height: 190,
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: point,
                initialZoom: 15,
                backgroundColor: AppColors.grayBg,
                interactionOptions: const InteractionOptions(
                  flags:
                      InteractiveFlag.pinchZoom | InteractiveFlag.doubleTapZoom,
                  keyboardOptions: KeyboardOptions.disabled(),
                ),
              ),
              children: [
                const OsmTileLayer(),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: point,
                      width: pin.size,
                      height: pin.height,
                      alignment: Alignment.topCenter,
                      child: pin,
                    ),
                  ],
                ),
              ],
            ),
            const Positioned(left: 8, bottom: 8, child: MapAttribution()),
          ],
        ),
      ),
    );
  }
}
