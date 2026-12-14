const {getAuth} = require("firebase-admin/auth");
const {initializeApp} = require("firebase-admin/app");
const {getFirestore, FieldValue} = require("firebase-admin/firestore");
const {defineSecret, defineString} = require("firebase-functions/params");
const {onCall, onRequest, HttpsError} = require("firebase-functions/v2/https");
const Stripe = require("stripe");

initializeApp();
const db = getFirestore();
const stripeKey = defineSecret("STRIPE_SECRET_KEY");
const webhookSecret = defineSecret("STRIPE_WEBHOOK_SECRET");
const stripePublishableKey = defineString("STRIPE_PUBLISHABLE_KEY", {default: ""});
const payments = db.collection("stripePayments");
const locks = db.collection("stripeCheckoutLocks");
const currency = "rsd";

function checkFirebaseTarget() {
  if (process.env.FUNCTIONS_EMULATOR !== "true") return;
  const useOnline = process.env.STRIPE_USE_ONLINE_FIREBASE === "true";
  const localAuth = Boolean(process.env.FIREBASE_AUTH_EMULATOR_HOST);
  const localFirestore = Boolean(process.env.FIRESTORE_EMULATOR_HOST);
  if (useOnline ? localAuth || localFirestore : !localAuth || !localFirestore) {
    throw new HttpsError("failed-precondition", "Firebase server je pokrenut u pogrešnom režimu.");
  }
}

async function checkoutUid(request) {
  checkFirebaseTarget();
  if (process.env.FUNCTIONS_EMULATOR === "true" &&
      process.env.STRIPE_USE_ONLINE_FIREBASE === "true") {
    const authorization = request.rawRequest.get("authorization") || "";
    const match = /^Bearer (\S+)$/i.exec(authorization);
    if (!match) throw new HttpsError("unauthenticated", "Prijavi se pre plaćanja.");
    try {
      return (await getAuth().verifyIdToken(match[1])).uid;
    } catch {
      throw new HttpsError("unauthenticated", "Prijavi se ponovo na Firebase.");
    }
  }
  if (!request.auth) throw new HttpsError("unauthenticated", "Prijavi se pre plaćanja.");
  return request.auth.uid;
}

function client() {
  const key = stripeKey.value();
  if (!key.startsWith("sk_test_") && !key.startsWith("rk_test_")) {
    throw new Error("Stripe sandbox key required");
  }
  return new Stripe(key);
}

function priceInMinorUnits(value) {
  const match = /^(\d+)(?:\.(\d{1,2}))?$/.exec(String(value));
  const amount = match ? Number(match[1]) * 100 +
    Number((match[2] || "").padEnd(2, "0")) : 0;
  if (!Number.isSafeInteger(amount) || amount <= 0) {
    throw new HttpsError("failed-precondition", "A product price is invalid.");
  }
  return amount;
}

async function reserveCheckout(uid) {
  const lock = locks.doc(uid);
  const userRef = db.collection("users").doc(uid);
  return db.runTransaction(async (tx) => {
    const active = (await tx.get(lock)).data();
    if (active) return {ref: payments.doc(active.paymentId)};

    const user = (await tx.get(userRef)).data();
    const cart = user?.userCart;
    if (!Array.isArray(cart) || !cart.length || cart.length > 50) {
      throw new HttpsError("failed-precondition", "Check the items in your cart.");
    }

    const productIds = new Set();
    const items = [];
    for (const item of cart) {
      if (!item || typeof item.productId !== "string" ||
          typeof item.cartId !== "string" || productIds.has(item.productId) ||
          !Number.isInteger(item.quantity) || item.quantity < 1 || item.quantity > 99) {
        throw new HttpsError("failed-precondition", "A cart item is invalid.");
      }
      productIds.add(item.productId);
      const matches = await tx.get(db.collection("products")
        .where("productId", "==", item.productId).limit(2));
      if (matches.size !== 1) {
        throw new HttpsError("failed-precondition", "A product is unavailable.");
      }
      const product = matches.docs[0].data();
      const stock = Number(product.productQuantity);
      if (!Number.isSafeInteger(stock) || stock < item.quantity ||
          typeof product.productTitle !== "string" || !product.productTitle.trim()) {
        throw new HttpsError("failed-precondition", "A product is unavailable in this quantity.");
      }
      items.push({
        cartId: item.cartId,
        productId: item.productId,
        quantity: item.quantity,
        unitAmount: priceInMinorUnits(product.productPrice),
        title: product.productTitle,
        image: product.productImage || "",
      });
    }

    const ref = payments.doc();
    const amount = items.reduce((sum, item) => sum + item.unitAmount * item.quantity, 0);
    if (!Number.isSafeInteger(amount) || amount > 99999999) {
      throw new HttpsError("failed-precondition", "The checkout total is invalid.");
    }
    const payment = {
      uid, items, amount, createdAt: Date.now(), status: "pending", kind: "payment_intent",
      userName: typeof user.userName === "string" ? user.userName : "",
    };
    tx.create(ref, payment);
    tx.create(lock, {paymentId: ref.id});
    return {ref};
  });
}

async function releaseCanceled(uid, ref) {
  const lock = locks.doc(uid);
  await db.runTransaction(async (tx) => {
    const [active, payment] = await tx.getAll(lock, ref);
    if (active.data()?.paymentId === ref.id && payment.data()?.status === "pending") {
      tx.update(ref, {status: "canceled"});
      tx.delete(lock);
    }
  });
}

function stripeCallable(operation, handler) {
  return onCall({secrets: [stripeKey]}, async (request) => {
    try {
      return await handler(request);
    } catch (error) {
      if (error instanceof HttpsError) throw error;

      const code = error?.code;
      const type = error?.type || error?.name;
      console.error("Stripe checkout failure", {operation, code, type});
      if (code === "amount_too_small") {
        throw new HttpsError("failed-precondition",
          "Iznos je ispod Stripe minimuma. Probaj sa većim ukupnim iznosom.");
      }
      if (type === "StripeAuthenticationError" || type === "StripePermissionError") {
        throw new HttpsError("failed-precondition",
          "Stripe odbija serverski testni ključ. Proveri STRIPE_SECRET_KEY.");
      }
      if (code === 7 || code === 16 || code === 2 ||
          code === "PERMISSION_DENIED" || code === "UNAUTHENTICATED") {
        throw new HttpsError("failed-precondition",
          "Firebase server ne može da pristupi bazi. Proveri servisni nalog i Firebase terminal.");
      }
      throw new HttpsError("internal",
        "Server nije završio obradu plaćanja. Pogledaj Stripe checkout failure u Firebase terminalu.");
    }
  });
}
exports.createStripePayment = stripeCallable("createStripePayment", async (request) => {
  const uid = await checkoutUid(request);
  const publishableKey = stripePublishableKey.value();
  if (!publishableKey.startsWith("pk_test_")) {
    throw new HttpsError("failed-precondition", "Podesi Stripe pk_test_ ključ u functions/.env.local.");
  }
  const stripe = client();
  const {ref} = await reserveCheckout(uid);
  const payment = (await ref.get()).data();
  if (payment?.status !== "pending" || payment.kind !== "payment_intent") {
    throw new HttpsError("failed-precondition", "Osveži korpu. Ako koristiš stare testne podatke, pokreni čistu emulatorsku bazu.");
  }

  if (!payment.intentId && Date.now() - payment.createdAt > 23 * 60 * 60 * 1000) {
    throw new HttpsError("failed-precondition", "Testno plaćanje je isteklo.");
  }
  let intent;
  try {
    intent = payment.intentId
      ? await stripe.paymentIntents.retrieve(payment.intentId)
      : await stripe.paymentIntents.create({
        amount: payment.amount,
        currency,
        payment_method_types: ["card"],
        metadata: {paymentId: ref.id},
      }, {idempotencyKey: ref.id});
  } catch (error) {
    if (!payment.intentId && error?.code === "amount_too_small") {
      await releaseCanceled(uid, ref);
    }
    throw error;
  }
  if (!payment.intentId) await ref.update({intentId: intent.id});

  if (intent.status === "succeeded") {
    const paid = await fulfillPayment(intent);
    return {paymentId: ref.id, paid};
  }
  if (intent.status === "canceled") {
    await releaseCanceled(uid, ref);
    throw new HttpsError("failed-precondition", "Pokušaj ponovo da otvoriš plaćanje.");
  }
  if (intent.status === "processing") return {paymentId: ref.id, paid: false};
  const cart = (await db.collection("users").doc(uid).get()).data()?.userCart;
  const itemsMatch = Array.isArray(cart) && cart.length === payment.items.length &&
    payment.items.every((item) => cart.some((entry) => entry?.cartId === item.cartId &&
      entry.productId === item.productId && entry.quantity === item.quantity));
  if (!itemsMatch) {
    await stripe.paymentIntents.cancel(intent.id);
    await releaseCanceled(uid, ref);
    throw new HttpsError("failed-precondition", "Sadržaj korpe je promenjen. Ponovo otvori plaćanje.");
  }
  return {paymentId: ref.id, clientSecret: intent.client_secret, publishableKey};
});

exports.stripePaymentStatus = stripeCallable("stripePaymentStatus", async (request) => {
  const uid = await checkoutUid(request);
  const paymentId = request.data?.paymentId;
  if (typeof paymentId !== "string" || !/^[A-Za-z0-9]{20}$/.test(paymentId)) {
    throw new HttpsError("invalid-argument", "Neispravna referenca uplate.");
  }
  const payment = (await payments.doc(paymentId).get()).data();
  if (!payment || payment.uid !== uid || payment.kind !== "payment_intent") {
    throw new HttpsError("not-found", "Uplata nije pronađena.");
  }
  if (payment.status === "paid") return {paid: true};
  if (!payment.intentId) return {paid: false};
  const intent = await client().paymentIntents.retrieve(payment.intentId);
  if (intent.status !== "succeeded") return {paid: false};
  return {paid: await fulfillPayment(intent)};
});

async function fulfillPayment(intent) {
  checkFirebaseTarget();
  const paymentId = intent.metadata?.paymentId;
  if (intent.livemode || intent.status !== "succeeded" ||
      typeof paymentId !== "string" || !/^[A-Za-z0-9]{20}$/.test(paymentId)) return false;

  const ref = payments.doc(paymentId);

  return db.runTransaction(async (tx) => {
    const payment = (await tx.get(ref)).data();
    if (!payment) return false;
    if (payment.status === "paid") return true;
    if (payment.kind !== "payment_intent" || payment.status !== "pending" ||
        (payment.intentId && payment.intentId !== intent.id) ||
        intent.amount_received !== payment.amount || intent.currency !== currency) {
      throw new Error("Stripe PaymentIntent does not match payment");
    }

    const userRef = db.collection("users").doc(payment.uid);
    const lockRef = locks.doc(payment.uid);
    const [user, lock] = await tx.getAll(userRef, lockRef);
    const cart = user.data()?.userCart;
    for (const [index, item] of payment.items.entries()) {
      const orderId = `${ref.id}_${index}`;
      tx.create(db.collection("orders").doc(orderId), {
        orderId,
        userId: payment.uid,
        productId: item.productId,
        productTitle: item.title,
        price: item.unitAmount * item.quantity / 100,
        totalPrice: payment.amount / 100,
        quantity: item.quantity,
        imageUrl: item.image,
        userName: payment.userName,
        orderDate: FieldValue.serverTimestamp(),
        paymentMode: "stripe_test",
        paymentStatus: "paid",
      });
    }
    if (Array.isArray(cart)) {
      const purchased = new Map(payment.items.map((item) => [item.cartId, item]));
      const remaining = cart.flatMap((item) => {
        const paid = purchased.get(item.cartId);
        if (!paid || paid.productId !== item.productId) return [item];
        const quantity = item.quantity - paid.quantity;
        return quantity > 0 ? [{...item, quantity}] : [];
      });
      tx.update(userRef, {userCart: remaining});
    }
    tx.update(ref, {status: "paid", intentId: intent.id, paidAt: FieldValue.serverTimestamp()});
    if (lock.data()?.paymentId === ref.id) tx.delete(lockRef);
    return true;
  });
}

exports.stripeWebhook = onRequest({secrets: [stripeKey, webhookSecret]}, async (req, res) => {
  if (req.method !== "POST") return res.sendStatus(405);
  let event;
  try {
    event = client().webhooks.constructEvent(
      req.rawBody, req.get("stripe-signature"), webhookSecret.value());
  } catch {
    return res.sendStatus(400);
  }
  if (event.livemode || event.type !== "payment_intent.succeeded") return res.sendStatus(200);
  try {
    await fulfillPayment(event.data.object);
    return res.sendStatus(200);
  } catch (error) {
    console.error("Stripe order fulfillment failed", event.id, error);
    return res.sendStatus(500);
  }
});
