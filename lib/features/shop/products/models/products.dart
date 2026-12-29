/// One rentable piece, shaped exactly like the API's `/products` item.
///
/// [price] is the integer NGN amount (source of truth for sorting);
/// [priceLabel] is the server's display string. The UI shows the label and
/// never formats money itself.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.priceLabel,
    required this.image,
    this.imageAspect = 0.8,
    required this.description,
    required this.fabric,
    required this.sizes,
    required this.availability,
    this.currency = 'NGN',
    this.rentalDays = 3,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    final price = (json['price'] as num?)?.toInt() ?? 0;
    final rentalDays = (json['rentalDays'] as num?)?.toInt() ?? 3;
    final label = json['priceLabel'] as String?;

    return Product(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '',
      category: json['category'] as String? ?? '',
      price: price,
      // The live server currently sends a literal '?' instead of '₦'.
      // Fix it once here; a correctly encoded label passes through untouched.
      priceLabel: label == null || label.isEmpty
          ? _fallbackLabel(price, rentalDays)
          : label.replaceFirst(RegExp(r'^\?'), '₦'),
      image: json['image'] as String? ?? '',
      imageAspect: (json['imageAspect'] as num?)?.toDouble() ?? 0.8,
      description: json['description'] as String? ?? '',
      fabric: json['fabric'] as String? ?? '',
      sizes: (json['sizes'] as List<dynamic>?)
              ?.map((size) => size.toString())
              .toList() ??
          const <String>[],
      availability: json['availability'] as String? ?? '',
      currency: json['currency'] as String? ?? 'NGN',
      rentalDays: rentalDays,
    );
  }

  final int id;
  final String name;
  final String category;
  final int price;
  final String priceLabel;
  final String image;

  /// width ÷ height of [image]. The image box uses this so the whole photo
  /// is visible with no crop and no letterboxing. Defaults to 0.8 (4:5).
  final double imageAspect;

  final String description;
  final String fabric;
  final List<String> sizes;
  final String availability;
  final String currency;
  final int rentalDays;

  /// Used when the server omits `priceLabel` but sends the integers.
  static String _fallbackLabel(int price, int rentalDays) {
    final digits = price.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+$)'),
          (match) => '${match.group(1)},',
        );
    return '₦$digits / $rentalDays days';
  }

  /// Handed to product details via `Get.arguments`, and used by the widget
  /// tests' fake client to serve sample products as API JSON.
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'price': price,
        'currency': currency,
        'rentalDays': rentalDays,
        'priceLabel': priceLabel,
        'image': image,
        'imageAspect': imageAspect,
        'description': description,
        'fabric': fabric,
        'availability': availability,
        'sizes': sizes,
      };
}
