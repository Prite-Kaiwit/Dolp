import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../theme/app_theme.dart';

class OsmTileLayer extends StatelessWidget {
  final ValueChanged<Object>? onError;

  const OsmTileLayer({super.key, this.onError});

  @override
  Widget build(BuildContext context) {
    // The public OSM tile server is for prototypes and light use only. Use a
    // suitable tile provider for a production release.
    return TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'com.example.moor_market',
      errorTileCallback: (tile, error, stackTrace) => onError?.call(error),
    );
  }
}

/// Credit OpenStreetMap asks every map to show.
class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        child: Text(
          '© OpenStreetMap contributors',
          style: TextStyle(fontSize: AppFont.tiny, color: AppColors.deepNavy),
        ),
      ),
    );
  }
}
