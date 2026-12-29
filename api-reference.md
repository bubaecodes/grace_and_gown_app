
# Grace & Gown API — Reference

**Base URL (local Herd vhost):** `https://graceandgown.thewarden.ng/api/`
**Auth:** Bearer token via Laravel Sanctum. Login/signup return `{ token, user }`; send `Authorization: Bearer <token>` on all other endpoints.
**Format:** JSON request/response. All endpoints respond with `Content-Type: application/json`.
**Interactive explorer:** `https://graceandgown.thewarden.ng/nimbus/` (dev-only, Nimbus API client; pinned at `a2e5db2`).

---

## Conventions

- Errors always use the envelope:
  ```json
  { "error": { "code": "STRING_CODE", "message": "Human readable" } }
  ```
- 401 = missing/invalid token (`UNAUTHORIZED`), 403 = forbidden (e.g. unverified email), 404 = not found (`NOT_FOUND`), 422 = validation (`VALIDATION_ERROR`), 429 = rate limited, 500 = server error (`INTERNAL`, message is generic).
- Money is integer NGN (e.g. `150000` = ₦150,000). Display strings come as `priceLabel`.
- Dates: `Y-m-d`; datetimes ISO-8601.
- Pagination: `?page=&limit=` → `{ items, page, limit, total }`.

---

## Auth

### POST /auth/signup
Create an unverified account and receive a 6-digit verification code.

**Request**
```json
{ "fullName": "Amara Grace", "email": "amara@example.com", "phone": "+2348012345678", "password": "Password1" }
```
Validation: `fullName` required string ≤255; `email` valid, unique; `phone` matches `^\+?[0-9 ]{7,20}$`; `password` ≥8 chars with a letter and a number.

**201** `{ "message": "Verification code sent", "email": "amara@example.com" }`
**422** validation error (e.g. duplicate email).

### POST /auth/login
**Request** `{ "email": "amara@example.com", "password": "Password1" }`

**200**
```json
{ "token": "1|aBcD...", "user": { "id": 1, "name": "Amara Grace", "email": "amara@example.com", "phone": "+2348012345678" } }
```
**422** bad credentials · **403** `{ "error": { "code": "EMAIL_NOT_VERIFIED", ... } }` — verify before login.

### POST /auth/verify-email
Activate the account; single-use code, 10-minute TTL; 10 attempts/min throttle.
**Request** `{ "email": "amara@example.com", "code": "482913" }`
**200** `{ "token": "...", "user": { ... } }` · **422** invalid/expired code · **429** throttled.

### POST /auth/resend-code
Resend the verification code (60s cooldown per email).
**Request** `{ "email": "amara@example.com" }`
**200** `{ "message": "Code sent" }` · **429** cooldown active.

### POST /auth/forgot-password
Issue a reset code (never reveals whether the email exists).
**Request** `{ "email": "amara@example.com" }`
**200** `{ "message": "Reset code sent" }`

### POST /auth/resend-reset
Resend the reset code (30s cooldown).
**Request** `{ "email": "amara@example.com" }`
**200** `{ "message": "Reset code sent" }` · **429** cooldown active.

### POST /auth/reset-password
10 attempts/min throttle.
**Request** `{ "email": "amara@example.com", "code": "482913", "newPassword": "NewPassword1" }`
**200** `{ "message": "Password updated" }` · **422** invalid/expired code.

### POST /auth/logout
Revokes the current token. **200/204** (no body).

### GET /user
Current authenticated user.
**200** `{ "id": 1, "name": "Amara Grace", "email": "...", "phone": "..." }`

---

## Catalogue

### GET /products
List products. Query params (all optional):

| Param | Values | Notes |
|---|---|---|
| `search` | string ≤191 | matches name/fabric, LIKE-escaped |
| `category` | White, Court, Trad, Accessories, Reception | |
| `sort` | `featured` (default), `price_asc`, `price_desc`, `name` | |
| `page` | int ≥1 | default 1 |
| `limit` | int 1–50 | default 20 |

**200**
```json
{
  "items": [
    {
      "id": 1, "name": "Aurelia Lace Gown", "category": "White",
      "price": 150000, "currency": "NGN", "rentalDays": 3,
      "priceLabel": "₦150,000 / 3 days",
      "image": "assets/images/products/aurelia-lace-gown.png", "imageAspect": 0.75,
      "description": "Corded lace A-line with illusion back.",
      "fabric": "Corded lace",
      "availability": "Available",
      "sizes": ["XS", "S", "M", "L", "XL"]
    }
  ],
  "page": 1, "limit": 20, "total": 14
}
```
`availability` is `Available` or `Limited`.

### GET /products/{id}
Single product, 404 if unknown.

### GET /categories
All 5 categories with live product counts.
**200**
```json
[
  { "id": 1, "label": "White", "title": "White Gowns", "icon": "white_gown",
    "cover": "assets/images/categories/white.png", "count": 5 }
]
```

---

## Wishlist

### GET /wishlist
Saved products for the current user. **200** `{ "items": [ Product ] }`

### POST /wishlist/{product}
Add to wishlist (idempotent). **201** `{ "message": "added" }` · **404** unknown product.

### DELETE /wishlist/{product}
Remove. **204**

---

## Payments (booking fee)

Booking fee is fixed at **₦20,000**, charged before a booking exists. Default gateway is the built-in `fake` driver (card success unless expiry is past; bank/USSD stay `pending` until the first status poll flips them to `success`). Real Paystack/Flutterwave integration is pending keys.

### POST /payments/initialize
**Request (card)**
```json
{ "amount": 20000, "currency": "NGN", "purpose": "booking_fee", "method": "card",
  "card": { "number": "4242424242424242", "expiry": "08/28", "cvv": "123", "holder": "Amara Grace" } }
```
Card details are tokenized/translated server-side; only `brand`, `last4`, `holder` are stored — never PAN/CVV.

**Request (bank transfer / USSD)** — same minus `card`; `method` = `bank_transfer` | `ussd`.

**200 (card)** `{ "status": "success", "paymentReference": "PAY-0001" }`
**200 (bank/USSD)**
```json
{ "status": "pending", "paymentReference": "PAY-0002",
  "instructions": { "bankName": "Demo Bank", "accountNumber": "0123456789", "accountName": "Grace & Gown Ltd" } }
```
(USSD variant returns `ussdCode` instead of account details.)
**422** amount/currency/purpose mismatch.

### GET /payments/{reference}/status
Polls the payment; with the fake driver a `pending` non-card payment flips to `success` on the first poll.
**200** `{ "status": "success" | "pending" | "failed" }` · **404** unknown reference.

---

## Bookings

### POST /bookings
Creates a booking **only after payment success**. Error codes: site-specific
`PAYMENT_NOT_FOUND` (402), `PAYMENT_NOT_COMPLETE` (402), `PAYMENT_ALREADY_USED` (409).

**Request**
```json
{ "date": "2026-11-28", "timeSlot": "11:00 AM", "style": "Bridal Fitting", "paymentReference": "PAY-0001" }
```

**201**
```json
{ "reference": "GG-0001", "date": "2026-11-28", "time": "11:00 AM",
  "style": "Bridal Fitting", "status": "Confirmed", "isPaid": true, "paymentReference": "PAY-0001" }
```

### GET /bookings/upcoming
The user's nearest future confirmed booking.
**200** `{ "booking": { ... } }` or `{ "booking": null }`

### DELETE /bookings/{reference}
Cancels. **204** · **404** unknown/foreign booking · **409** already cancelled (`CONFLICT`).
Cancelled bookings keep their payment row (no refund flow yet).

---

## Profile

### GET /profile
**200** `{ "id": 1, "name": "Amara Grace", "email": "...", "phone": "..." }`

### PATCH /profile
Partial update.
**Request** `{ "name": "...", "email": "...", "phone": "..." }` (all optional)
**200** updated user · **422** invalid email/phone or duplicate email.

---

## Addresses

### GET /addresses
**200** `[ { "id": 1, "label": "Home", "recipient": "Amara Grace", "line": "27 Bode Thomas Street", "city": "Surulere, Lagos", "phone": "+234...", "isDefault": true } ]`

### POST /addresses
**Request** `{ "label": "Home", "recipient": "Amara Grace", "line": "27 Bode Thomas Street", "city": "Surulere, Lagos", "phone": "+234...", "isDefault": false }`
**201** `Address` (server enforces single default; first address becomes default automatically).

### PATCH /addresses/{id}
Partial update, same fields. **200** `Address` · **404** foreign/unknown.

### DELETE /addresses/{id}
**204** (if the default was deleted, the first remaining becomes default).

### PATCH /addresses/{id}/default
Mark one address default, clear all others. **200** `Address`

---

## Payment methods

### GET /payment-methods
**200** `[ { "id": 1, "brand": "Visa", "last4": "4242", "expiry": "08/27", "holder": "Amara Grace", "isDefault": true } ]`

### POST /payment-methods
**Request** `{ "cardNumber": "4242424242424242", "expiry": "08/27", "holder": "Amara Grace" }`
Brand derived from first digit (4→Visa else Mastercard). Only last4/brand/expiry/holder are stored.
**201** `PaymentMethod`

### DELETE /payment-methods/{id}
**204**

### PATCH /payment-methods/{id}/default
**200** `PaymentMethod`

---

## Notifications

### GET /notifications
**200** `{ "unreadCount": 2, "items": [ { "id": 1, "title": "Fitting confirmed", "body": "...", "type": "booking", "createdAt": "2026-11-19T10:00:00+00:00", "read": false } ] }`

### PATCH /notifications/{id}/read
**200** updated notification · **404** unknown/foreign.

### PATCH /notifications/read-all
**200** `{ "message": "ok" }`

### DELETE /notifications
Clears all. **204**

---

## Security settings

1:1 with the user. Defaults (created on first read): biometricLock=false, marketingEmails=true, orderUpdates=true.

### GET /security-settings
**200** `{ "biometricLock": false, "marketingEmails": true, "orderUpdates": true }`

### PUT /security-settings
Partial update.
**Request** `{ "biometricLock": true }` (other keys optional)
**200** updated settings.

---

## Miscellaneous

### GET /health
**200** `{ "status": "ok" }`

## Notes & limits

- References (`GG-####`, `PAY-####`) are server-generated, unique, and never accepted from the client.
- A payment reference can be consumed by exactly one booking.
- `recent searches` and promo carousels are client-side/static — no endpoints.
- Fake gateway is the only implemented driver; real card processing, refunds, webhooks, and booking history (beyond "upcoming") are not implemented yet.
