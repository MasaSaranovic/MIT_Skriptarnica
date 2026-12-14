import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skriptarnicaftn/models/order_model.dart';
import 'package:skriptarnicaftn/providers/order_provider.dart';
import 'package:skriptarnicaftn/screens/inner_screen/orders/orders_widget.dart';
import 'package:skriptarnicaftn/services/assets_manager.dart';
import 'package:skriptarnicaftn/widgets/empty_bag.dart';
import 'package:skriptarnicaftn/widgets/title_text.dart';

class OrdersScreen extends StatefulWidget {
  static const routeName = '/OrderScreen';
  const OrdersScreen(
      {super.key, this.fromPayment = false, this.paymentConfirmed = false});

  final bool fromPayment;
  final bool paymentConfirmed;
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  Future<List<OrdersModel>>? _orders;
  @override
  Widget build(BuildContext context) {
    final ordersProvider = context.read<OrderProvider>();
    return Scaffold(
        appBar: AppBar(
          title: const TitlesTextWidget(
            label: 'Placed orders',
          ),
          actions: [
            if (widget.fromPayment)
              IconButton(
                tooltip: 'Osveži porudžbine',
                onPressed: () => setState(() {
                  _orders = ordersProvider.fetchOrder();
                }),
                icon: const Icon(Icons.refresh),
              ),
          ],
          bottom: widget.fromPayment
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(48),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text(
                      widget.paymentConfirmed
                          ? 'Uplata je potvrđena.'
                          : 'Proveravamo uplatu. Osveži porudžbine za nekoliko sekundi.',
                    ),
                  ),
                )
              : null,
        ),
        body: FutureBuilder<List<OrdersModel>>(
          future: _orders ??= ordersProvider.fetchOrder(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            } else if (snapshot.hasError) {
              return Center(
                child: SelectableText(snapshot.error.toString()),
              );
            } else if (!snapshot.hasData || ordersProvider.getOrders.isEmpty) {
              return EmptyBagWidget(
                imagePath: "${AssetsManager.imagePath}/bag/order.png",
                title: "No orders has been placed yet",
                subtitle: "",
                buttonText: "Shop now",
              );
            }
            return ListView.separated(
              itemCount: snapshot.data!.length,
              itemBuilder: (ctx, index) {
                return Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                  child: OrdersWidget(
                      ordersModel: ordersProvider.getOrders[index]),
                );
              },
              separatorBuilder: (BuildContext context, int index) {
                return const Divider(
                    // thickness: 8,
                    // color: Colors.red,
                    );
              },
            );
          },
        ));
  }
}
