import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skriptarnicaftn/models/cart_model.dart';
import 'package:skriptarnicaftn/providers/cart_provider.dart';
import 'package:skriptarnicaftn/widgets/subtitle_text.dart';

class QuantityBottomSheetWidget extends StatefulWidget {
  const QuantityBottomSheetWidget({super.key, required this.cartModel});

  final CartModel cartModel;

  @override
  State<QuantityBottomSheetWidget> createState() =>
      _QuantityBottomSheetWidgetState();
}

class _QuantityBottomSheetWidgetState extends State<QuantityBottomSheetWidget> {
  bool _saving = false;
  @override
  Widget build(BuildContext context) {
    final cartProvider = context.read<CartProvider>();
    return Column(
      children: [
        const SizedBox(
          height: 20,
        ),
        Container(
          height: 6,
          width: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12.0),
            color: Colors.grey,
          ),
        ),
        const SizedBox(
          height: 20,
        ),
        Expanded(
          child: ListView.builder(
              // physics: NeverScrollableScrollPhysics(),
              // shrinkWrap: true,
              itemCount: 25,
              itemBuilder: (context, index) {
                return InkWell(
                  onTap: _saving
                      ? null
                      : () async {
                          setState(() => _saving = true);
                          try {
                            await cartProvider.updateQty(
                              productId: widget.cartModel.productId,
                              qty: index + 1,
                            );
                            if (!context.mounted) return;
                            Navigator.pop(context);
                          } catch (_) {
                            if (!mounted) return;
                            setState(() => _saving = false);
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('Količina nije sačuvana.'),
                              ),
                            );
                          }
                        },
                  child: Center(
                      child: Padding(
                    padding: const EdgeInsets.all(4.0),
                    child: SubtitleTextWidget(label: "${index + 1}"),
                  )),
                );
              }),
        ),
      ],
    );
  }
}
