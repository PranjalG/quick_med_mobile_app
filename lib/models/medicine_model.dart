class Medicine {
  final String id;
  final String name;
  final String saltId;
  final String manufacturer;
  final double mrp;
  final double price;
  final String discount;
  final String deliveryTime;
  final bool rxRequired;
  final int stockQty;
  final String? categoryId;

  /// Public product photo URL (`medicines.image_url`, migration 015). Null
  /// until a photo is uploaded; the UI then shows a dosage-form illustration.
  final String? imageUrl;
  bool isFavorite;

  /// Nothing left on the shelf — the UI must not allow adding this to a cart.
  bool get isOutOfStock => stockQty <= 0;

  Medicine({
    required this.id,
    required this.name,
    required this.saltId,
    required this.manufacturer,
    required this.mrp,
    required this.price,
    required this.discount,
    required this.deliveryTime,
    this.rxRequired = false,
    this.stockQty = 0,
    this.categoryId,
    this.imageUrl,
    this.isFavorite = false,
  });

  factory Medicine.fromJson(Map<String, dynamic> json) {
    final double mrpVal = (json['mrp'] as num?)?.toDouble() ?? 0.0;
    final double priceVal =
        (json['discounted_price'] as num?)?.toDouble() ?? 0.0;

    // Calculate discount percentage dynamically based on MRP and discounted price
    int discountPct = 0;
    if (mrpVal > 0 && mrpVal > priceVal) {
      discountPct = (((mrpVal - priceVal) / mrpVal) * 100).round();
    }
    final discountStr = discountPct > 0 ? '$discountPct% OFF' : '0% OFF';

    return Medicine(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      saltId: json['salt_id'] as String? ?? '',
      manufacturer: json['manufacturer'] as String? ?? '',
      mrp: mrpVal,
      price: priceVal,
      discount: discountStr,
      deliveryTime: '30 min delivery',
      rxRequired: json['prescription_required'] as bool? ?? false,
      stockQty: (json['stock_qty'] as num?)?.toInt() ?? 0,
      categoryId: json['category_id'] as String?,
      imageUrl: _nonEmpty(json['image_url'] as String?),
      isFavorite: false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'salt_id': saltId,
      'manufacturer': manufacturer,
      'mrp': mrp,
      'discounted_price': price,
      'prescription_required': rxRequired,
      'stock_qty': stockQty,
      'category_id': categoryId,
      'image_url': imageUrl,
    };
  }

  static String? _nonEmpty(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
