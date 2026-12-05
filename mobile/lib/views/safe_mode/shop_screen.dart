import 'package:flutter/material.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/safe_mode_controller.dart';
import 'package:adera_mobile/views/welcome.dart';

/// Safe Mode: an ordinary-looking shopping screen. It is a picture only: nothing can be bought, no payment is taken,
/// and it holds no word about the real app or her case. "Sign in" under Profile is the way back, behind her PIN if set.
class ShopColors {
  static const bg = Color(0xFFF6F6F4);
  static const card = Colors.white;
  static const ink = Color(0xFF222222);
  static const muted = Color(0xFF767676);
  static const accent = Color(0xFF2F6F5E);
  static const soft = Color(0xFFE8F0EC);
  static const line = Color(0xFFE3E3E0);
}

/// Generic demonstration products. Icons, not photos, so nothing is downloaded and nothing looks personal.
class ShopProduct {
  const ShopProduct(this.key, this.category, this.icon, this.price, this.tint);
  final String key;
  final String category;
  final IconData icon;
  final int price; // in whole units, shown with a neutral "Br" label
  final Color tint;
}

const kShopCategories = ['home', 'kitchen', 'clothing', 'beauty', 'stationery', 'garden'];
const kShopProducts = <ShopProduct>[
  ShopProduct('towel', 'home', Icons.dry_cleaning_outlined, 320, Color(0xFFE7EEF7)),
  ShopProduct('lamp', 'home', Icons.light_outlined, 890, Color(0xFFF7F0E1)),
  ShopProduct('cushion', 'home', Icons.weekend_outlined, 450, Color(0xFFF3E8EE)),
  ShopProduct('kettle', 'kitchen', Icons.coffee_maker_outlined, 1250, Color(0xFFE9F3EC)),
  ShopProduct('cups', 'kitchen', Icons.coffee_outlined, 280, Color(0xFFF7F0E1)),
  ShopProduct('pan', 'kitchen', Icons.soup_kitchen_outlined, 960, Color(0xFFE7EEF7)),
  ShopProduct('scarf', 'clothing', Icons.checkroom_outlined, 540, Color(0xFFF3E8EE)),
  ShopProduct('sandals', 'clothing', Icons.ice_skating_outlined, 700, Color(0xFFE9F3EC)),
  ShopProduct('soap', 'beauty', Icons.spa_outlined, 120, Color(0xFFE9F3EC)),
  ShopProduct('lotion', 'beauty', Icons.water_drop_outlined, 260, Color(0xFFE7EEF7)),
  ShopProduct('notebook', 'stationery', Icons.menu_book_outlined, 150, Color(0xFFF7F0E1)),
  ShopProduct('pens', 'stationery', Icons.edit_outlined, 90, Color(0xFFF3E8EE)),
  ShopProduct('pot', 'garden', Icons.local_florist_outlined, 380, Color(0xFFE9F3EC)),
  ShopProduct('watering', 'garden', Icons.water_outlined, 420, Color(0xFFE7EEF7)),
];

const kCategoryIcons = {
  'home': Icons.chair_outlined,
  'kitchen': Icons.kitchen_outlined,
  'clothing': Icons.checkroom_outlined,
  'beauty': Icons.spa_outlined,
  'stationery': Icons.edit_note_outlined,
  'garden': Icons.yard_outlined,
};

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});
  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  int tab = 0;
  String query = '';
  String? category;
  final favourites = <String>{}; // in memory only: the shop remembers nothing

  void openCategory(String c) => setState(() {
        category = c;
        tab = 3;
      });

  void toggleFav(String k) => setState(() => favourites.contains(k) ? favourites.remove(k) : favourites.add(k));

  @override
  Widget build(BuildContext context) {
    final pages = [
      _ShopHome(onCategory: openCategory, onSearch: (q) => setState(() { query = q; category = null; tab = 3; }), favourites: favourites, onFav: toggleFav),
      _Categories(onCategory: openCategory),
      _ProductGrid(products: kShopProducts.where((p) => favourites.contains(p.key)).toList(), favourites: favourites, onFav: toggleFav,
          empty: context.t('shop.no_favourites')),
      _ProductsPage(query: query, category: category, favourites: favourites, onFav: toggleFav,
          onClear: () => setState(() { query = ''; category = null; })),
      const _ShopProfile(),
    ];
    final titles = ['shop.name', 'shop.categories', 'shop.favourites', 'shop.products', 'shop.profile'];
    return Scaffold(
      key: const Key('shop_screen'),
      backgroundColor: ShopColors.bg,
      appBar: AppBar(
        backgroundColor: ShopColors.bg,
        surfaceTintColor: ShopColors.bg,
        title: Text(context.t(titles[tab]), style: const TextStyle(color: ShopColors.ink, fontWeight: FontWeight.w700)),
        actions: [IconButton(onPressed: () => setState(() => tab = 2), icon: const Icon(Icons.favorite_border, color: ShopColors.ink))],
      ),
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        indicatorColor: ShopColors.soft,
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.storefront_outlined), label: context.t('shop.home')),
          NavigationDestination(icon: const Icon(Icons.grid_view_outlined), label: context.t('shop.categories')),
          NavigationDestination(icon: const Icon(Icons.favorite_border), label: context.t('shop.favourites')),
          NavigationDestination(icon: const Icon(Icons.shopping_bag_outlined), label: context.t('shop.products')),
          NavigationDestination(icon: const Icon(Icons.person_outline), label: context.t('shop.profile')),
        ],
      ),
    );
  }
}

class _ShopHome extends StatelessWidget {
  const _ShopHome({required this.onCategory, required this.onSearch, required this.favourites, required this.onFav});
  final void Function(String) onCategory;
  final void Function(String) onSearch;
  final Set<String> favourites;
  final void Function(String) onFav;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
        TextField(
          key: const Key('shop_search'),
          textInputAction: TextInputAction.search,
          onSubmitted: onSearch,
          decoration: InputDecoration(
            hintText: context.t('shop.search'),
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: ShopColors.line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: ShopColors.line)),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: ShopColors.accent, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('shop.banner_title'), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(context.t('shop.banner_sub'), style: const TextStyle(color: Color(0xFFD9EAE3))),
              ]),
            ),
            const Icon(Icons.local_shipping_outlined, color: Colors.white, size: 36),
          ]),
        ),
        const SizedBox(height: 18),
        Text(context.t('shop.categories'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ShopColors.ink)),
        const SizedBox(height: 10),
        SizedBox(
          height: 86,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final c in kShopCategories)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: InkWell(
                  onTap: () => onCategory(c),
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 76,
                    child: Column(children: [
                      CircleAvatar(radius: 26, backgroundColor: ShopColors.soft, child: Icon(kCategoryIcons[c], color: ShopColors.accent)),
                      const SizedBox(height: 6),
                      Text(context.t('shop.cat.$c'), style: const TextStyle(fontSize: 12, color: ShopColors.ink), overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        Text(context.t('shop.popular'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ShopColors.ink)),
        const SizedBox(height: 10),
        _Grid(products: kShopProducts.take(6).toList(), favourites: favourites, onFav: onFav),
      ]);
}

class _Categories extends StatelessWidget {
  const _Categories({required this.onCategory});
  final void Function(String) onCategory;
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        for (final c in kShopCategories)
          Card(
            color: ShopColors.card,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: ShopColors.line)),
            child: ListTile(
              leading: CircleAvatar(backgroundColor: ShopColors.soft, child: Icon(kCategoryIcons[c], color: ShopColors.accent)),
              title: Text(context.t('shop.cat.$c')),
              subtitle: Text(context.t('shop.items', {'n': '${kShopProducts.where((p) => p.category == c).length}'})),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onCategory(c),
            ),
          ),
      ]);
}

class _ProductsPage extends StatelessWidget {
  const _ProductsPage({required this.query, required this.category, required this.favourites, required this.onFav, required this.onClear});
  final String query;
  final String? category;
  final Set<String> favourites;
  final void Function(String) onFav;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final q = query.trim().toLowerCase();
    final list = kShopProducts
        .where((p) => category == null || p.category == category)
        .where((p) => q.isEmpty || context.t('shop.p.${p.key}').toLowerCase().contains(q))
        .toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (category != null || q.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Wrap(children: [
            InputChip(
              label: Text(category != null ? context.t('shop.cat.$category') : '"$query"'),
              onDeleted: onClear,
            ),
          ]),
        ),
      Expanded(child: _ProductGrid(products: list, favourites: favourites, onFav: onFav, empty: context.t('shop.no_results'))),
    ]);
  }
}

class _ProductGrid extends StatelessWidget {
  const _ProductGrid({required this.products, required this.favourites, required this.onFav, required this.empty});
  final List<ShopProduct> products;
  final Set<String> favourites;
  final void Function(String) onFav;
  final String empty;
  @override
  Widget build(BuildContext context) => products.isEmpty
      ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(empty, style: const TextStyle(color: ShopColors.muted))))
      : SingleChildScrollView(padding: const EdgeInsets.all(16), child: _Grid(products: products, favourites: favourites, onFav: onFav));
}

class _Grid extends StatelessWidget {
  const _Grid({required this.products, required this.favourites, required this.onFav});
  final List<ShopProduct> products;
  final Set<String> favourites;
  final void Function(String) onFav;
  @override
  Widget build(BuildContext context) => GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.78,
        children: [for (final p in products) _ProductCard(p: p, fav: favourites.contains(p.key), onFav: () => onFav(p.key))],
      );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.p, required this.fav, required this.onFav});
  final ShopProduct p;
  final bool fav;
  final VoidCallback onFav;
  @override
  Widget build(BuildContext context) => Material(
        color: ShopColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: ShopColors.line)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => showModalBottomSheet<void>(context: context, builder: (_) => _ProductSheet(p: p)),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Stack(children: [
                  Container(
                    decoration: BoxDecoration(color: p.tint, borderRadius: BorderRadius.circular(10)),
                    child: Center(child: Icon(p.icon, size: 48, color: ShopColors.ink.withValues(alpha: 0.7))),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: IconButton(
                      key: Key('fav_${p.key}'),
                      onPressed: onFav,
                      icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: fav ? const Color(0xFFB4475A) : ShopColors.muted, size: 20),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 8),
              Text(context.t('shop.p.${p.key}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text('${p.price} Br', style: const TextStyle(color: ShopColors.accent, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );
}

class _ProductSheet extends StatelessWidget {
  const _ProductSheet({required this.p});
  final ShopProduct p;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(height: 120, decoration: BoxDecoration(color: p.tint, borderRadius: BorderRadius.circular(12)), child: Icon(p.icon, size: 64)),
          const SizedBox(height: 12),
          Text(context.t('shop.p.${p.key}'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          Text('${p.price} Br', style: const TextStyle(fontSize: 17, color: ShopColors.accent, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(context.t('shop.generic_description'), style: const TextStyle(color: ShopColors.muted)),
          const SizedBox(height: 14),
          // A picture of a shop, not a shop: the button only says the item is out of stock.
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ShopColors.accent),
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('shop.out_of_stock'))));
            },
            child: Text(context.t('shop.add_to_basket')),
          ),
        ]),
      );
}

class _ShopProfile extends StatelessWidget {
  const _ShopProfile();

  Future<void> signIn(BuildContext context) async {
    final safe = SafeModeController.instance;
    if (safe.requirePin && safe.hasPin) {
      final ok = await showDialog<bool>(context: context, builder: (_) => const PinDialog());
      if (ok != true || !context.mounted) return;
    }
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SplashScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        const CircleAvatar(radius: 34, backgroundColor: ShopColors.soft, child: Icon(Icons.person_outline, size: 34, color: ShopColors.accent)),
        const SizedBox(height: 10),
        Center(child: Text(context.t('shop.guest'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
        const SizedBox(height: 16),
        for (final (icon, key) in [(Icons.receipt_long_outlined, 'shop.orders'), (Icons.location_on_outlined, 'shop.addresses'), (Icons.help_outline, 'shop.help')])
          ListTile(leading: Icon(icon), title: Text(context.t(key)), subtitle: Text(context.t('shop.nothing_here'))),
        const Divider(),
        ListTile(
          key: const Key('shop_sign_in'),
          leading: const Icon(Icons.login),
          title: Text(context.t('shop.sign_in')),
          onTap: () => signIn(context),
        ),
      ]);
}

/// Neutral PIN prompt. Wrong tries are counted; after five, it refuses for five minutes.
class PinDialog extends StatefulWidget {
  const PinDialog({super.key});
  @override
  State<PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<PinDialog> {
  final pin = TextEditingController();
  String? error;

  void submit() {
    final safe = SafeModeController.instance;
    if (safe.pinLocked) {
      setState(() => error = context.t('shop.pin_locked'));
      return;
    }
    if (safe.checkPin(pin.text)) {
      Navigator.pop(context, true);
    } else {
      pin.clear();
      setState(() => error = safe.pinLocked ? context.t('shop.pin_locked') : context.t('shop.pin_wrong'));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.t('shop.pin_title')),
        content: TextField(
          key: const Key('shop_pin'),
          controller: pin,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          onSubmitted: (_) => submit(),
          decoration: InputDecoration(errorText: error, counterText: ''),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.t('shop.cancel'))),
          FilledButton(key: const Key('shop_pin_ok'), onPressed: submit, child: Text(context.t('shop.continue'))),
        ],
      );
}
