class Endpoints {
  Endpoints._();

  static const health = 'health';

  // --- Auth ---
  static const signup = 'auth/signup';
  static const login = 'auth/login';
  static const verifyEmail = 'auth/verify-email';
  static const resendCode = 'auth/resend-code';
  static const forgotPassword = 'auth/forgot-password';
  static const resendReset = 'auth/resend-reset';
  static const resetPassword = 'auth/reset-password';
  static const logout = 'auth/logout';
  static const user = 'user';

  // --- Catalogue ---
  static const products = 'products';
  static String product(int id) => 'products/$id';
  static const categories = 'categories';

  // --- Wishlist ---
  static const wishlist = 'wishlist';
  static String wishlistItem(int product) => 'wishlist/$product';

  // --- Payments (booking fee) ---
  static const paymentsInitialize = 'payments/initialize';
  static String paymentStatus(String reference) =>
      'payments/$reference/status';

  // --- Bookings ---
  static const bookings = 'bookings';
  static const bookingsUpcoming = 'bookings/upcoming';
  static String booking(String reference) => 'bookings/$reference';

  // --- Profile ---
  static const profile = 'profile';

  // --- Addresses ---
  static const addresses = 'addresses';
  static String address(int id) => 'addresses/$id';
  static String addressDefault(int id) => 'addresses/$id/default';

  // --- Payment methods ---
  static const paymentMethods = 'payment-methods';
  static String paymentMethod(int id) => 'payment-methods/$id';
  static String paymentMethodDefault(int id) =>
      'payment-methods/$id/default';

  // --- Notifications ---
  static const notifications = 'notifications';
  static String notificationRead(int id) => 'notifications/$id/read';
  static const notificationsReadAll = 'notifications/read-all';

  // --- Security settings ---
  static const securitySettings = 'security-settings';
}
