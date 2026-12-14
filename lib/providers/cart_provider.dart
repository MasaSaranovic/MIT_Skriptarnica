import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:skriptarnicaftn/models/cart_model.dart';
import 'package:skriptarnicaftn/providers/products_provider.dart';
import 'package:skriptarnicaftn/services/my_app_functions.dart';
import 'package:uuid/uuid.dart';

class CartProvider with ChangeNotifier {
  final Map<String, CartModel> _cartItems = {};
  Map<String, CartModel> get getCartitems {
    return _cartItems;
  }

  final userstDb = FirebaseFirestore.instance.collection("users");
  final _auth = FirebaseAuth.instance;

  // Firebase
  Future<void> addToCartFirebase({
    required String productId,
    required int qty,
    required BuildContext context,
  }) async {
    final User? user = _auth.currentUser;
    if (user == null) {
      MyAppFunctions.showErrorOrWarningDialog(
        context: context,
        subtitle: "Please login first",
        fct: () {},
      );
      return;
    }
    final uid = user.uid;
    final cartId = const Uuid().v4();
    try {
      await userstDb.doc(uid).update({
        'userCart': FieldValue.arrayUnion([
          {
            'cartId': cartId,
            'productId': productId,
            'quantity': qty,
          }
        ])
      });
      await fetchCart();
      Fluttertoast.showToast(msg: "Item has been added");
    } catch (e) {
      rethrow;
    }
  }

  Future<void> removeCartItemFromFirestore({
    required String cartId,
    required String productId,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Prijavi se pre izmene korpe.');

    final db = FirebaseFirestore.instance;
    final userRef = userstDb.doc(user.uid);
    await db.runTransaction((transaction) async {
      final snapshot = await transaction.get(userRef);
      final cart = snapshot.data()?['userCart'];
      if (cart is! List) return;
      final hasItem = cart.any((item) =>
          item is Map &&
          item['cartId'] == cartId &&
          item['productId'] == productId);
      if (!hasItem) return;

      transaction.update(userRef, {
        'userCart': cart
            .where((item) => item is! Map || item['productId'] != productId)
            .toList(),
      });
    });

    if (_auth.currentUser?.uid != user.uid) return;
    if (_cartItems[productId]?.cartId == cartId) {
      _cartItems.remove(productId);
      notifyListeners();
    }
    Fluttertoast.showToast(msg: 'Proizvod je uklonjen iz korpe.');
  }

  Future<void> clearCartFromFirebase() async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Prijavi se pre izmene korpe.');

    await userstDb.doc(user.uid).update({'userCart': []});
    if (_auth.currentUser?.uid != user.uid) return;

    clearLocalCart();
    Fluttertoast.showToast(msg: 'Korpa je ispražnjena.');
  }

  Future<void> fetchCart({bool replace = false}) async {
    final User? user = _auth.currentUser;
    if (user == null) {
      _cartItems.clear();
      return;
    }
    try {
      final userDoc = await userstDb.doc(user.uid).get();
      final data = userDoc.data();
      if (_auth.currentUser?.uid != user.uid) return;
      if (replace) _cartItems.clear();
      if (data == null || !data.containsKey('userCart')) {
        if (replace) notifyListeners();
        return;
      }
      final leng = userDoc.get("userCart").length;
      for (int index = 0; index < leng; index++) {
        _cartItems.putIfAbsent(
          userDoc.get("userCart")[index]['productId'],
          () => CartModel(
              cartId: userDoc.get("userCart")[index]['cartId'],
              productId: userDoc.get("userCart")[index]['productId'],
              quantity: userDoc.get("userCart")[index]['quantity']),
        );
      }
    } catch (e) {
      rethrow;
    }
    notifyListeners();
  }

  //Local
  void addProductToCart({required String productId}) {
    _cartItems.putIfAbsent(
      productId,
      () => CartModel(
          cartId: const Uuid().v4(), productId: productId, quantity: 1),
    );
    notifyListeners();
  }

  bool isProdinCart({required String productId}) {
    return _cartItems.containsKey(productId);
  }

  double getTotal({required ProductsProvider productsProvider}) {
    double total = 0.0;
    _cartItems.forEach((key, value) {
      final getCurrProduct = productsProvider.findByProductId(value.productId);
      if (getCurrProduct == null) {
        total += 0;
      } else {
        total += double.parse(getCurrProduct.productPrice) * value.quantity;
      }
    });
    return total;
  }

  int getQty() {
    int total = 0;
    _cartItems.forEach((key, value) {
      total += value.quantity;
    });
    return total;
  }

  Future<void> updateQty({
    required String productId,
    required int qty,
  }) async {
    if (qty < 1 || qty > 99) throw ArgumentError.value(qty, 'qty');
    final item = _cartItems[productId];
    if (item == null) throw StateError('Stavka više nije u korpi.');

    final user = _auth.currentUser;
    if (user != null) {
      final userRef = userstDb.doc(user.uid);
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snapshot = await transaction.get(userRef);
        final cart = snapshot.data()?['userCart'];
        if (cart is! List) throw StateError('Korpa nije pronađena.');
        final index = cart.indexWhere((entry) =>
            entry is Map &&
            entry['cartId'] == item.cartId &&
            entry['productId'] == productId);
        if (index < 0) throw StateError('Stavka više nije u korpi.');

        final updatedCart = List<dynamic>.of(cart);
        updatedCart[index] = {...(cart[index] as Map), 'quantity': qty};
        transaction.update(userRef, {'userCart': updatedCart});
      });
    }

    if (_auth.currentUser?.uid != user?.uid ||
        _cartItems[productId]?.cartId != item.cartId) {
      return;
    }
    _cartItems[productId] =
        CartModel(cartId: item.cartId, productId: productId, quantity: qty);
    notifyListeners();
  }

  void clearLocalCart() {
    _cartItems.clear();
    notifyListeners();
  }

  void removeOneItem({required String productId}) {
    _cartItems.remove(productId);
    notifyListeners();
  }
}
