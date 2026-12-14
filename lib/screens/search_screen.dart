import 'package:dynamic_height_grid_view/dynamic_height_grid_view.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skriptarnicaftn/consts/app_colors.dart';
import 'package:skriptarnicaftn/models/product_model.dart';
import 'package:skriptarnicaftn/providers/products_provider.dart';
import 'package:skriptarnicaftn/services/assets_manager.dart';
import 'package:skriptarnicaftn/widgets/products/product_widget.dart';
import 'package:skriptarnicaftn/widgets/title_text.dart';

class SearchScreen extends StatefulWidget {
  static const routName = "/SearchScreen";
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final searchTextController = TextEditingController();
  late final Stream<List<ProductModel>> _catalog;

  @override
  void initState() {
    super.initState();
    _catalog = context.read<ProductsProvider>().fetchProductsStream();
  }

  @override
  void dispose() {
    searchTextController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final productsProvider = context.read<ProductsProvider>();
    final category = ModalRoute.of(context)?.settings.arguments as String?;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(
          leading: Padding(
            padding: const EdgeInsets.all(8),
            child: Image.asset('${AssetsManager.imagePath}/logo.png'),
          ),
          title: Text(category ?? 'Search Products'),
        ),
        body: StreamBuilder<List<ProductModel>>(
          stream: _catalog,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(child: SelectableText(snapshot.error.toString()));
            }
            final catalog = snapshot.data;
            if (catalog == null) {
              return const Center(child: CircularProgressIndicator());
            }

            final categoryProducts = category == null
                ? catalog
                : catalog
                    .where((product) => product.productCategory
                        .toLowerCase()
                        .contains(category.toLowerCase()))
                    .toList();
            final visibleProducts = productsProvider.searchQuery(
              searchText: searchTextController.text.trim(),
              passedList: categoryProducts,
            );

            return Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  const SizedBox(height: 15),
                  TextField(
                    controller: searchTextController,
                    decoration: InputDecoration(
                      hintText: 'Search',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          FocusScope.of(context).unfocus();
                          setState(searchTextController.clear);
                        },
                        icon: const Icon(
                          Icons.clear,
                          color: AppColors.lightCardColor,
                        ),
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 15),
                  Expanded(
                    child: visibleProducts.isEmpty
                        ? const Center(
                            child: TitlesTextWidget(label: 'No products found'),
                          )
                        : DynamicHeightGridView(
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            crossAxisCount: 2,
                            itemCount: visibleProducts.length,
                            builder: (context, index) => ProductWidget(
                              productId: visibleProducts[index].productId,
                            ),
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
