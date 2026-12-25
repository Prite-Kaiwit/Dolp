import 'product.dart';
import 'user.dart';

enum SellerKind { all, shops, people }

class NearbyShop {
  final UserModel shop;
  final double distanceKm;
  final bool isOpenNow;

  /// The shop's active listings that fit the search, or all of them when
  /// nothing was searched for.
  final List<ProductModel> matchingListings;

  const NearbyShop({
    required this.shop,
    required this.distanceKm,
    required this.isOpenNow,
    required this.matchingListings,
  });

  int get matchingListingCount => matchingListings.length;
}
