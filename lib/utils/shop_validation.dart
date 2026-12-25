import '../constants/categories.dart';
import '../constants/shop_limits.dart';
import '../models/shop_profile.dart';

/// Returns a Thai error message for an invalid [shop], or null when valid.
String? validateShopProfile(ShopProfile shop) =>
    validateShopInfo(
      name: shop.shopName,
      description: shop.description,
      categories: shop.categories,
    ) ??
    validateOpeningHours(shop.openingHours) ??
    validateShopLocationLabel(shop.locationLabel);

String? validateShopInfo({
  required String name,
  required String description,
  required List<String> categories,
}) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return 'กรุณากรอกชื่อร้าน';
  if (trimmed.length > kMaxShopNameLength) {
    return 'ชื่อร้านยาวเกิน $kMaxShopNameLength ตัวอักษร';
  }
  if (description.trim().length > kMaxShopDescriptionLength) {
    return 'คำอธิบายร้านยาวเกิน $kMaxShopDescriptionLength ตัวอักษร';
  }
  if (categories.length < kMinShopCategories) {
    return 'เลือกหมวดสินค้าอย่างน้อย $kMinShopCategories หมวด';
  }
  if (categories.length > kMaxShopCategories) {
    return 'เลือกหมวดสินค้าได้ไม่เกิน $kMaxShopCategories หมวด';
  }
  if (categories.any((c) => !kListingCategories.contains(c))) {
    return 'หมวดสินค้าไม่ถูกต้อง';
  }
  return null;
}

String? validateOpeningHours(OpeningHours hours) {
  if (hours.isEmpty) return 'กรุณาระบุเวลาเปิดอย่างน้อย 1 วัน';
  if (hours.days.values.any((d) => d.openMinute == d.closeMinute)) {
    return 'เวลาเปิดและปิดต้องไม่ตรงกัน';
  }
  return null;
}

String? validateShopLocationLabel(String label) =>
    label.trim().isEmpty ? 'กรุณาเลือกที่ตั้งร้าน' : null;
