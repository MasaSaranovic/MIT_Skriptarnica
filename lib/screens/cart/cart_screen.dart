import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:skriptarnicaftn/providers/cart_provider.dart';
import 'package:skriptarnicaftn/screens/cart/bottom_checkout.dart';
import 'package:skriptarnicaftn/screens/cart/cart_widget.dart';
import 'package:skriptarnicaftn/services/assets_manager.dart';
import 'package:skriptarnicaftn/services/my_app_functions.dart';
import 'package:skriptarnicaftn/widgets/empty_bag.dart';
import 'package:skriptarnicaftn/widgets/title_text.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:skriptarnicaftn/screens/inner_screen/orders/orders_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final cartProvider = Provider.of<CartProvider>(context);
    return cartProvider.getCartitems.isEmpty
        ? Scaffold(
            body: EmptyBagWidget(
              imagePath: "${AssetsManager.imagePath}/bag/checkout.png",
              title: "Your Cart is Empty",
              subtitle:
                  "Looks like you haven't added \n anything to your cart yet.",
              buttonText: "Shop Now",
            ),
          )
        : Scaffold(
            bottomSheet: CartBottomSheetWidget(
              function: _isLoading ? null : startCheckout,
            ),
            appBar: AppBar(
              leading: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Image.asset("${AssetsManager.imagePath}/logo.png"),
              ),
              title: TitlesTextWidget(
                  label: "Cart(${cartProvider.getCartitems.length})"),
              actions: [
                IconButton(
                  tooltip: 'Refresh cart after payment',
                  onPressed: _isLoading ? null : refreshCart,
                  icon: const Icon(Icons.refresh),
                ),
                IconButton(
                  onPressed: () {
                    MyAppFunctions.showErrorOrWarningDialog(
                      isError: false,
                      context: context,
                      subtitle: "Clear cart?",
                      fct: () async {
                        try {
                          await cartProvider.clearCartFromFirebase();
                        } catch (_) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Korpa nije ispražnjena.')),
                          );
                        }
                      },
                    );
                  },
                  icon: const Icon(Icons.delete_forever_rounded),
                )
              ],
            ),
            body: Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    itemCount: cartProvider.getCartitems.length,
                    itemBuilder: (context, index) {
                      return ChangeNotifierProvider.value(
                          value:
                              cartProvider.getCartitems.values.toList()[index],
                          child: const CartWidget());
                    },
                  ),
                ),
                const SizedBox(
                  height: kBottomNavigationBarHeight + 10,
                ),
              ],
            ));
  }

  Future<void> refreshCart() async {
    if (_isLoading) return;
    final cartProvider = context.read<CartProvider>();
    setState(() => _isLoading = true);
    try {
      await cartProvider.fetchCart(replace: true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not refresh the cart.')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> startCheckout() async {
    if (_isLoading) return;
    if (kDebugMode &&
        !const bool.fromEnvironment('USE_FIREBASE_EMULATORS') &&
        !const bool.fromEnvironment('USE_LOCAL_STRIPE_FUNCTIONS')) {
      await MyAppFunctions.showErrorOrWarningDialog(
        context: context,
        subtitle:
            'Za testno plaćanje u VS Code-u izaberi jedan od Stripe test profila.',
        fct: () {},
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final result = await FirebaseFunctions.instance
          .httpsCallable('createStripePayment')
          .call();
      if (!mounted) return;
      final data = Map<String, dynamic>.from(result.data as Map);
      final paymentId = data['paymentId'] as String;
      final clientSecret = data['clientSecret'] as String?;
      if (clientSecret != null) {
        Stripe.publishableKey = data['publishableKey'] as String;
        await Stripe.instance.applySettings();
        await Stripe.instance.initPaymentSheet(
          paymentSheetParameters: SetupPaymentSheetParameters(
            paymentIntentClientSecret: clientSecret,
            merchantDisplayName: 'FTN Skriptarnica',
          ),
        );
        if (!mounted) return;
        await Stripe.instance.presentPaymentSheet();
      }

      var paid = data['paid'] == true;
      if (!mounted) return;
      final cartProvider = context.read<CartProvider>();
      if (!paid) {
        try {
          final status = await FirebaseFunctions.instance
              .httpsCallable('stripePaymentStatus')
              .call({'paymentId': paymentId});
          paid = (status.data as Map)['paid'] == true;
        } on FirebaseFunctionsException catch (error) {
          debugPrint('Provera Stripe uplate: ${error.code}');
        }
      }
      if (!mounted) return;
      if (paid) {
        try {
          await cartProvider.fetchCart(replace: true);
        } catch (_) {
          debugPrint('Korpa nije osvežena posle potvrđene uplate.');
        }
      }
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              OrdersScreen(fromPayment: true, paymentConfirmed: paid),
        ),
      );
    } on StripeException catch (error) {
      if (!mounted || error.error.code == FailureCode.Canceled) return;
      await MyAppFunctions.showErrorOrWarningDialog(
        context: context,
        subtitle: error.error.localizedMessage ?? 'Plaćanje nije uspelo.',
        fct: () {},
      );
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      await MyAppFunctions.showErrorOrWarningDialog(
        context: context,
        subtitle: switch (error.code) {
          'not-found' ||
          'unavailable' =>
            'Checkout nije dostupan. Proveri da Firebase Functions emulator radi na portu 5001 i da je učitao createStripePayment.',
          'unauthenticated' => 'Prijavi se testnim nalogom pre plaćanja.',
          _ => error.message ?? 'Checkout trenutno nije dostupan.',
        },
        fct: () {},
      );
    } catch (_) {
      if (!mounted) return;
      await MyAppFunctions.showErrorOrWarningDialog(
        context: context,
        subtitle: 'Nije moguće pokrenuti plaćanje. Pokušaj ponovo.',
        fct: () {},
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}
