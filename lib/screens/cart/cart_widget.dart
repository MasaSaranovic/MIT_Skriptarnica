import 'package:fancy_shimmer_image/fancy_shimmer_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skriptarnicaftn/consts/app_colors.dart';
import 'package:skriptarnicaftn/models/cart_model.dart';
import 'package:skriptarnicaftn/providers/cart_provider.dart';
import 'package:skriptarnicaftn/providers/products_provider.dart';
import 'package:skriptarnicaftn/screens/cart/quantity_btm_sheet.dart';
import 'package:skriptarnicaftn/widgets/products/heart_btn.dart';
import 'package:skriptarnicaftn/widgets/subtitle_text.dart';
import 'package:skriptarnicaftn/widgets/title_text.dart';

class CartWidget extends StatelessWidget {
  const CartWidget({super.key});

  @override
  Widget build(BuildContext context) {
    Size size = MediaQuery.of(context).size;
    final cartModel = Provider.of<CartModel>(context);
    final productsProvider = Provider.of<ProductsProvider>(context);
    final getCurrProduct =
        productsProvider.findByProductId(cartModel.productId);
    final cartProvider = context.read<CartProvider>();
    final removeButton = IconButton(
      tooltip: 'Ukloni iz korpe',
      onPressed: () async {
        try {
          await cartProvider.removeCartItemFromFirestore(
            cartId: cartModel.cartId,
            productId: cartModel.productId,
          );
        } catch (_) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Proizvod nije uklonjen iz korpe.')),
          );
        }
      },
      icon: const Icon(Icons.clear, color: AppColors.lightCardColor),
    );
    return getCurrProduct == null
        ? ListTile(
            title: const Text('Proizvod nije dostupan'),
            subtitle: Text(cartModel.productId),
            trailing: removeButton,
          )
        : FittedBox(
            child: IntrinsicWidth(
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12.0),
                      child: FancyShimmerImage(
                        imageUrl: getCurrProduct.productImage,
                        height: size.height * 0.2,
                        width: size.height * 0.2,
                        boxFit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(
                      width: 10,
                    ),
                    IntrinsicWidth(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                width: size.width * 0.6,
                                child: TitlesTextWidget(
                                  label: getCurrProduct.productTitle,
                                  maxLines: 2,
                                ),
                              ),
                              Column(
                                children: [
                                  removeButton,
                                  HeartButtonWidget(
                                    productId: getCurrProduct.productId,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              SubtitleTextWidget(
                                label: "${getCurrProduct.productPrice} RSD",
                                color: AppColors.lightCardColor,
                              ),
                              const Spacer(),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  await showModalBottomSheet(
                                    backgroundColor: Theme.of(context)
                                        .scaffoldBackgroundColor,
                                    shape: const RoundedRectangleBorder(
                                      borderRadius: BorderRadius.only(
                                        topLeft: Radius.circular(30),
                                        topRight: Radius.circular(30),
                                      ),
                                    ),
                                    context: context,
                                    builder: (context) {
                                      return QuantityBottomSheetWidget(
                                          cartModel: cartModel);
                                    },
                                  );
                                },
                                icon: const Icon(Icons.arrow_right),
                                label: Text(
                                  "${cartModel.quantity}",
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(width: 1),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(30.0),
                                  ),
                                ),
                              ),
                            ],
                          )
                        ],
                      ),
                    )
                  ],
                ),
              ),
            ),
          );
  }
}
