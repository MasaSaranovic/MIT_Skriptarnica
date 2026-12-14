import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skriptarnicaftn/providers/cart_provider.dart';
import 'package:skriptarnicaftn/providers/order_provider.dart';
import 'package:skriptarnicaftn/providers/products_provider.dart';
import 'package:skriptarnicaftn/providers/user_provider.dart';
import 'package:skriptarnicaftn/providers/viewed_recently_provider.dart';
import 'package:skriptarnicaftn/providers/wishlist_provider.dart';
import 'package:skriptarnicaftn/screens/auth/forgot_password.dart';
import 'package:skriptarnicaftn/screens/auth/login.dart';
import 'package:skriptarnicaftn/screens/auth/register.dart';
import 'package:skriptarnicaftn/screens/inner_screen/orders/orders_screen.dart';
import 'package:skriptarnicaftn/screens/inner_screen/product_details.dart';
import 'package:skriptarnicaftn/screens/inner_screen/view_recently.dart';
import 'package:skriptarnicaftn/screens/inner_screen/wishlist.dart';
import 'package:skriptarnicaftn/screens/root_screen.dart';
import 'package:skriptarnicaftn/screens/search_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final Future<FirebaseApp> _firebase = _initializeFirebase();

  Future<FirebaseApp> _initializeFirebase() async {
    final app = await Firebase.initializeApp();

    const useLocalFirebase = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
    const useLocalStripe = bool.fromEnvironment('USE_LOCAL_STRIPE_FUNCTIONS');
    const host = '10.0.2.2';

    if (kDebugMode && (useLocalFirebase || useLocalStripe)) {
      FirebaseFirestore.instance.settings =
          const Settings(persistenceEnabled: false);
      FirebaseFunctions.instance.useFunctionsEmulator(host, 5001);
      debugPrint(
        'Firebase catalog: ${app.options.projectId} '
        '(${useLocalFirebase ? 'local' : 'online'})',
      );
    }
    if (kDebugMode && useLocalFirebase) {
      FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
      await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    }

    return app;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _firebase,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
          );
        } else if (snapshot.hasError) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Scaffold(
              body: Center(
                child: SelectableText(snapshot.error.toString()),
              ),
            ),
          );
        }

        return MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ProductsProvider()),
            ChangeNotifierProvider(create: (_) => CartProvider()),
            ChangeNotifierProvider(create: (_) => WishlistProvider()),
            ChangeNotifierProvider(create: (_) => ViewedProdProvider()),
            ChangeNotifierProvider(create: (_) => UserProvider()),
            ChangeNotifierProvider(create: (_) => OrderProvider()),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'FTN Skriptarnica',
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(
                seedColor: Colors.deepPurple,
              ),
              useMaterial3: true,
            ),
            home: const LoginScreen(),
            routes: {
              ProductDetailsScreen.routName: (context) =>
                  const ProductDetailsScreen(),
              WishlistScreen.routName: (context) => const WishlistScreen(),
              ViewedRecentlyScreen.routName: (context) =>
                  const ViewedRecentlyScreen(),
              RegisterScreen.routName: (context) => const RegisterScreen(),
              RootScreen.routeName: (context) => const RootScreen(),
              LoginScreen.routeName: (context) => const LoginScreen(),
              OrdersScreen.routeName: (context) => const OrdersScreen(),
              ForgotPasswordScreen.routeName: (context) =>
                  const ForgotPasswordScreen(),
              SearchScreen.routName: (context) => const SearchScreen(),
            },
          ),
        );
      },
    );
  }
}
