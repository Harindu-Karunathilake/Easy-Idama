/// Fixed lists used across the app.
class ListingCategories {
  ListingCategories._();

  static const land = 'Land';
  static const house = 'House';
  static const apartment = 'Apartment';
  static const commercial = 'Commercial';

  static const all = [land, house, apartment, commercial];

  /// Older listings used "Home" for houses.
  static String normalize(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'home':
      case 'house':
        return house;
      case 'apartment':
        return apartment;
      case 'commercial':
        return commercial;
      default:
        return land;
    }
  }
}

enum SizeUnit {
  perches('perches', 'Perches', 'P'),
  acres('acres', 'Acres', 'A'),
  sqft('sqft', 'Sq. ft', 'sq ft');

  const SizeUnit(this.key, this.label, this.short);

  final String key;
  final String label;
  final String short;

  static SizeUnit fromKey(String? key) =>
      SizeUnit.values.firstWhere((u) => u.key == key, orElse: () => SizeUnit.perches);

  /// 1 acre = 160 perches; 1 perch = 272.25 sq ft.
  double toPerches(double value) {
    switch (this) {
      case SizeUnit.perches:
        return value;
      case SizeUnit.acres:
        return value * 160;
      case SizeUnit.sqft:
        return value / 272.25;
    }
  }
}

class SriLanka {
  SriLanka._();

  static const districts = [
    'Ampara', 'Anuradhapura', 'Badulla', 'Batticaloa', 'Colombo', 'Galle',
    'Gampaha', 'Hambantota', 'Jaffna', 'Kalutara', 'Kandy', 'Kegalle',
    'Kilinochchi', 'Kurunegala', 'Mannar', 'Matale', 'Matara', 'Monaragala',
    'Mullaitivu', 'Nuwara Eliya', 'Polonnaruwa', 'Puttalam', 'Ratnapura',
    'Trincomalee', 'Vavuniya',
  ];

  /// Approximate centre of the island, used as the default map position.
  static const centerLat = 7.8731;
  static const centerLng = 80.7718;
}

class ListingFeatures {
  ListingFeatures._();

  /// Quick picks in the listing form; sellers can add their own too.
  static const suggestions = [
    'Clear deed', 'Electricity', 'Water supply', 'Road access',
    'Main road frontage', 'Bank loan facility', 'Residential zone',
    'Commercial zone', 'Paddy land', 'Coconut land', 'Tea land',
    'Rubber land', 'Sea view', 'Lake view', 'Mountain view',
    'Close to town', 'Close to school', 'Gated community', 'Parking',
    'Furnished',
  ];
}

class ReportReasons {
  ReportReasons._();

  static const listing = [
    'Fake or misleading listing',
    'Wrong price or details',
    'Property already sold',
    'Suspected fraud or scam',
    'Duplicate listing',
    'Offensive content',
    'Other',
  ];

  static const user = [
    'Spam or scam',
    'Harassment or abuse',
    'Asking for payment outside the app',
    'Pretending to be someone else',
    'Other',
  ];
}
