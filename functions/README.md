## Stripe test sa postojećim Firebase nalozima i bazom

Profil **Stripe test (Firebase online)** koristi postojeći Firebase Auth i Firestore projekta mitskriptarnica26. Funkcije za Stripe rade lokalno. Testno plaćanje kreira porudžbinu označenu kao Stripe test i ažurira korpu u postojećoj bazi. Za probu koristi namenski nalog i proizvod.

1. Pokreni Stripe listener za payment_intent.succeeded i podesi ključeve kao u lokalnoj vežbi.
2. U Firebase konzoli otvori Project settings → Service accounts. Preuzmi JSON ključ servisnog naloga za mitskriptarnica26 sa pristupom bazi. Sačuvaj ga van repozitorijuma. U PowerShell terminalu postavi punu putanju do ključa:

       $env:GOOGLE_APPLICATION_CREDENTIALS = 'C:\bezbedan-folder\firebase-admin.json'

3. Zaustavi prethodne Firebase emulatore ako koriste port 5001. U istom PowerShell terminalu pokreni samo funkcije:

       powershell.exe -NoProfile -ExecutionPolicy Bypass -File functions/start-stripe-lab.ps1 -OnlineFirebase

4. U VS Code-u pokreni **Stripe test (Firebase online)** i prijavi se postojećim nalogom. Dodaj proizvod iz online kataloga i klikni Checkout.

# Stripe PaymentSheet na Android emulatoru

Za vežbu koristi Stripe Sandbox i lokalne Firebase emulatore.

Ako Stripe ključevi nisu popunjeni, skripta pokreće samo Auth i Firestore. Lokalna prijava i registracija tada rade, a Checkout postaje dostupan posle podešavanja ključeva i ponovnog pokretanja skripte.

1. U prvom terminalu pokreni Stripe listener i ostavi ga otvorenog.

       stripe.cmd listen --events payment_intent.succeeded --forward-to http://127.0.0.1:5001/mitskriptarnica26/us-central1/stripeWebhook

2. U funkcijama podesi ključeve iz istog Stripe Sandbox-a.

   - U `functions/.secret.local` upiši `STRIPE_SECRET_KEY=sk_test_...` i `STRIPE_WEBHOOK_SECRET=whsec_...`. Tajnu potpisa kopiraj iz trenutnog Stripe listenera.
   - U `functions/.env.local` upiši `STRIPE_PUBLISHABLE_KEY=pk_test_...`. Primer je u `functions/.env.local.example`.

3. U drugom terminalu pokreni Firebase emulatore.

       powershell.exe -NoProfile -ExecutionPolicy Bypass -File functions/start-stripe-lab.ps1

   Ako imaš ranije sačuvanu lokalnu bazu sa nedovršenim testnim uplatama, za ovu vežbu pokreni svežu lokalnu bazu bez uvoza starih podataka.

4. U trećem terminalu učitaj testni proizvod.

       powershell.exe -NoProfile -ExecutionPolicy Bypass -File functions/seed-stripe-lab.ps1

5. U VS Code-u izaberi Android emulator i profil **Stripe test (Android emulator)**. Zaustavi prethodnu Flutter sesiju i ponovo pokreni aplikaciju. Registruj lokalni nalog i dodaj testni proizvod u korpu.

6. Klikni **Checkout**. U Stripe formu unesi `4242 4242 4242 4242`, datum u budućnosti i bilo koji trocifreni CVC. Aplikacija otvara **Porudžbine** nakon zatvaranja forme. Ako je uplata još u obradi, osveži porudžbine.

Server obračunava cenu iz Firestore-a i kreira porudžbinu tek kad Stripe potvrdi uspešnu testnu uplatu. Stripe webhook i provera statusa koriste isti transakcioni upis, tako da isti PaymentIntent može da proizvede samo jedan skup stavki porudžbine. Potvrda statusa čita stanje direktno iz Stripe-a. Stripe terminal prikazuje HTTP 200 za obrađeni događaj.

Kod prihvata testne Stripe ključeve. Zalihe se proveravaju pri početku plaćanja i ne rezervišu se.
