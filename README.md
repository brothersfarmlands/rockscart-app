# RocksCart – Flutter app (Android + iPhone)

Flutter version of the RocksCart grocery app, built from the web UI reference. It runs against the RocksCart
API (`rockscart-backend`): the catalogue, prices, coupons, sign-in, addresses, wishlist, orders, tracking,
notifications and chat all come from the server.

## What is inside

| Area | Screens |
| --- | --- |
| Start | Splash, Login (mobile number, WhatsApp updates checkbox, Google button), OTP |
| Shop | Home (banner slider with video, category tabs, best sellers, offers), Categories, Category with sub-category side list, Product (pack sizes, "More types of …"), Search (English + Hindi names) |
| Buy | Cart (coupons, free-delivery progress), Checkout (address, payment method), Order placed ("Forgot to add something?" – 30-minute window, no extra fee), Track order / order details, My Orders (reorder) |
| Offers | My Deals (banners, coupons, free-delivery strip – no products) |
| Account | Profile (Light/Dark appearance), Wishlist, Saved Addresses, Payment Settings, Notification Preferences, Notifications, Account Privacy, About Us, Share App, Help & Support, Chat assistant |

Bottom bar: Home · Categories · My Deals · Orders · Profile.

## Run it

1. Install Flutter **3.27 or newer** (tested with Flutter 3.47): https://docs.flutter.dev/get-started/install
2. Start the backend (`rockscart-backend`, `npm start`); it listens on port 4000.
3. In this folder:

   ```bash
   flutter pub get
   flutter run            # on a connected Android phone, Android emulator or iPhone simulator
   ```

### Which API the app talks to

Set it at build time with `--dart-define=API_URL=…`. Without it:

| Where the app runs | Default API address |
| --- | --- |
| Android emulator | `http://10.0.2.2:4000` (the computer running the emulator) |
| iPhone simulator, desktop, Chrome | `http://localhost:4000` |

**A real phone** can't reach `localhost` on your computer. Use the computer's Wi-Fi address (same network):

```bash
flutter run --dart-define=API_URL=http://192.168.1.20:4000
```

Photo and video links that the API sends with `localhost` in them are pointed at that same address by the app.
Setting the backend's `PUBLIC_MEDIA_BASE_URL` to `http://192.168.1.20:4000/media` works too.

- **Plain http** is allowed only for development: Android debug/profile builds (`usesCleartextTraffic`) and
  local addresses on iPhone (`NSAllowsLocalNetworking`). Release builds need an `https` API.
- **Chrome** (`flutter run -d chrome`) also needs the page's address in the backend's `CORS_ORIGINS`.
- **Sign-in codes**: while the backend runs with `OTP_EXPOSE_DEV_CODE=true` (development only), the OTP screen
  shows the code, so no SMS provider is needed.

Checks:

```bash
flutter analyze   # code check – no issues
flutter test      # 106 tests against an in-memory copy of the API: price rules, search, sign-in,
                  # orders and add-items, every screen at phone size (light and dark)
```

The tests never need the backend. Their catalogue comes from `test/fixtures/*.json`, real API responses; refresh
them from a running backend when the API changes:

```bash
cd test/fixtures && B=http://localhost:4000/v1
curl -s $B/categories > categories.json; curl -s "$B/products?limit=500" > products.json
curl -s "$B/banners?placement=home" > banners_home.json; curl -s "$B/banners?placement=deals" > banners_deals.json
curl -s $B/config > config.json; curl -s $B/coupons > coupons.json
```

## Before publishing to the stores

- App id is `com.rockscart.rockscart` (Android `android/app/build.gradle.kts`, iOS in Xcode → Runner → Signing). Change it if you want another id.
- Add your signing keys (Android keystore, Apple developer team).
- App name ("RocksCart") and the launcher icons are already set. To regenerate icons from
  `assets/launcher/`: `flutter pub run flutter_launcher_icons`.
- Version is in `pubspec.yaml` (`version: 1.0.0+1`).

## Project layout

```
lib/
  main.dart            app start (the splash screen loads the shop and signs back in)
  api.dart             HTTP client: API address, tokens, refresh, error codes, media URLs
  app.dart             MaterialApp, themes, toast helper
  router.dart          every screen has a path (/product/tomato, /category/fruits?sub=citrus, /track/<order id> …)
  theme.dart           brand colours (light + dark) and fonts
  models.dart          Product, Category, Order, Address … read from API responses (money in paise)
  catalogue.dart       products, categories, banners, sub-categories, "more types" groups, search
  pricing.dart         delivery fee, free-delivery limit, coupons, add-items window (values from GET /config, /coupons)
  chatbot.dart         chat: asks POST /chat, answers on its own when offline
  store.dart           signed-in account, cart, wishlist, addresses, orders, preferences, inbox
  widgets/             shared pieces: page frame, bottom bar, product card, banner slider …
  screens/             one file per screen
test/
  fake_backend.dart    in-memory API with the real routes and response shapes
  fixtures/            saved API responses
```

## Where things come from

| What | Source |
| --- | --- |
| Products, prices, packs, stock, categories, sub-categories, banners and video, coupons | Super Admin portal → API |
| Delivery fee, free-delivery limit, add-items window, payment methods, support phone/email/hours | `GET /v1/config` (set in the portal) |
| Sign-in | `POST /v1/auth/otp/request` and `/verify`; the refresh token is kept in the phone's secure storage |
| Addresses, wishlist, notification preferences, theme, name and email | `/v1/me/…` |
| Orders, coupon checks, adding items, cancelling, tracking (rider, timeline) | `/v1/orders/…` |
| Notifications inbox | `GET /v1/me/notifications` |
| Cart, saved payment labels | kept on the phone; prices are checked again by the server when the order is placed |

Money is handled in **paise** everywhere, as the API sends it; `formatINR` shows rupees (₹38, ₹12.50).

## Not connected yet

- **Continue with Google**: shows "coming soon"; the API has no Google sign-in.
- **Online payments**: UPI/card go through Razorpay Checkout (`lib/payments.dart`) when the backend runs with
  `ONLINE_PAYMENTS=razorpay`. An unpaid order shows "Pay now" on its order page. Payment Settings keeps labels on the phone only.
- **Change mobile number** and **Delete account**: no API endpoint; the app explains that support does this
  (delete signs out and clears the phone).
- **Push notifications**: the app doesn't register a device token yet (`PUT /v1/me/devices` is ready on the API).
- **Share App** invite link, About Us social buttons and Account Privacy switches are on-phone only.
- `assets/data/catalogue.json` and the photos in `assets/products/`, `assets/categories/` and `assets/banners/`
  are no longer read; the backend's seed uses its own copy. They can be removed to make the app smaller.

## Fonts

Montserrat and Nunito Sans are bundled under the SIL Open Font License (see `assets/fonts/OFL-*.txt`).
