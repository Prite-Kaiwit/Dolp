import 'package:flutter/material.dart';

import '../../models/product.dart';
import '../../models/user.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_parts.dart';
import '../../widgets/product_image.dart';
import '../auth/login_screen.dart';
import 'create_listing_screen.dart';
import 'product_detail_screen.dart';
import '../../utils/thai_format.dart';

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({super.key});

  @override
  State<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends State<MyListingsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppState();

    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        if (appState.currentUser.role == UserRole.guest) {
          return Scaffold(
            appBar: AppBar(title: const Text('ประกาศของฉัน')),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('เข้าสู่ระบบเพื่อจัดการประกาศของคุณ'),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const LoginScreen(),
                      ),
                    ),
                    child: const Text('เข้าสู่ระบบ'),
                  ),
                ],
              ),
            ),
          );
        }

        final myProducts = appState.products
            .where((product) => product.sellerId == appState.currentUser.id)
            .toList();
        final active = myProducts
            .where((product) => product.status == ListingStatus.active)
            .toList();
        final reserved = myProducts
            .where((product) => product.status == ListingStatus.reserved)
            .toList();
        final sold = myProducts
            .where((product) => product.status == ListingStatus.sold)
            .toList();
        final hidden = myProducts
            .where((product) => product.status == ListingStatus.hidden)
            .toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text('ประกาศของฉัน'),
            bottom: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                Tab(text: 'กำลังขาย (${active.length})'),
                Tab(text: 'มีคนนัด (${reserved.length})'),
                Tab(text: 'ขายแล้ว (${sold.length})'),
                Tab(text: 'ซ่อน (${hidden.length})'),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openListingForm(),
            backgroundColor: AppColors.oceanBlue,
            icon: const Icon(Icons.add, color: Colors.white),
            label: const Text(
              'ลงประกาศใหม่',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: [
              _buildProductList(active, ListingStatus.active),
              _buildProductList(reserved, ListingStatus.reserved),
              _buildProductList(sold, ListingStatus.sold),
              _buildProductList(hidden, ListingStatus.hidden),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProductList(List<ProductModel> products, ListingStatus status) {
    if (products.isEmpty) {
      return EmptyNote(
        icon: Icons.inventory_2_outlined,
        title: switch (status) {
          ListingStatus.active => 'ยังไม่มีของที่กำลังลงขาย',
          ListingStatus.reserved => 'ยังไม่มีคนนัดซื้อ',
          ListingStatus.sold => 'ยังไม่มีของที่ขายแล้ว',
          ListingStatus.hidden => 'ไม่มีประกาศที่ซ่อนไว้',
        },
        detail: status == ListingStatus.active
            ? 'ถ่ายรูปแล้วลงประกาศให้คนใกล้ๆ เห็นได้เลย'
            : null,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 4, 4, 96),
      itemCount: products.length,
      separatorBuilder: (_, _) => const Divider(height: 1, endIndent: 14),
      itemBuilder: (context, index) =>
          _buildListingCard(products[index], status),
    );
  }

  Widget _buildListingCard(ProductModel product, ListingStatus status) {
    return InkWell(
      onTap: () => Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ProductDetailScreen(product: product),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.medium),
              child: SizedBox.square(
                dimension: 84,
                child: ProductImage.forProduct(product),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    product.type == ListingType.donate
                        ? 'ฟรี'
                        : formatBaht(product.price),
                    style: const TextStyle(
                      fontSize: AppFont.strong,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '${product.locationLabel}  '
                    'ลงประกาศ ${formatThaiAgo(product.createdAt)}',
                    style: const TextStyle(
                      fontSize: AppFont.small,
                      color: AppColors.graySecondary,
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerLeft,
                    ),
                    onPressed: () => _showExactAddress(product),
                    child: const Text('ดูที่อยู่จริง'),
                  ),
                ],
              ),
            ),
            PopupMenuButton<_ListingAction>(
              tooltip: 'จัดการประกาศ',
              onSelected: (action) => _handleAction(product, action),
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: _ListingAction.edit,
                  child: Text('แก้ไข'),
                ),
                if (status == ListingStatus.active)
                  const PopupMenuItem(
                    value: _ListingAction.hide,
                    child: Text('ซ่อนประกาศ'),
                  ),
                if (status == ListingStatus.hidden ||
                    status == ListingStatus.sold)
                  const PopupMenuItem(
                    value: _ListingAction.show,
                    child: Text('แสดงอีกครั้ง'),
                  ),
                if (status == ListingStatus.active ||
                    status == ListingStatus.hidden)
                  const PopupMenuItem(
                    value: _ListingAction.sold,
                    child: Text('ทำเครื่องหมายว่าขายแล้ว'),
                  ),
                if (status != ListingStatus.reserved)
                  const PopupMenuItem(
                    value: _ListingAction.delete,
                    child: Text('ลบประกาศ'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _handleAction(ProductModel product, _ListingAction action) {
    final appState = AppState();
    switch (action) {
      case _ListingAction.edit:
        _openListingForm(product.id);
        break;
      case _ListingAction.hide:
        appState.setListingStatus(product.id, ListingStatus.hidden);
        break;
      case _ListingAction.show:
        appState.setListingStatus(product.id, ListingStatus.active);
        break;
      case _ListingAction.sold:
        appState.setListingStatus(product.id, ListingStatus.sold);
        break;
      case _ListingAction.delete:
        _confirmDelete(product);
        break;
    }
  }

  Future<void> _openListingForm([String? productId]) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CreateListingScreen(productId: productId),
      ),
    );
  }

  void _showExactAddress(ProductModel product) {
    final exact = AppState().getExactLocationFor(
      product.id,
      AppState().currentUser.id,
    );
    if (exact == null) {
      _showMessage('ไม่พบข้อมูลที่อยู่จริงของประกาศนี้');
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ที่อยู่หรือจุดสังเกต'),
        content: Text(
          exact.exactAddress.isEmpty
              ? 'คุณยังไม่ได้บันทึกที่อยู่หรือจุดสังเกตไว้'
              : exact.exactAddress,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('ปิด'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(ProductModel product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ลบประกาศนี้?'),
        content: const Text('เมื่อลบแล้วจะไม่สามารถกู้คืนประกาศได้'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ยกเลิก'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('ลบประกาศ'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final error = AppState().deleteListing(product.id);
    if (error != null) _showMessage(error);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

enum _ListingAction { edit, hide, show, sold, delete }
