import 'package:cloud_firestore/cloud_firestore.dart';

enum ProfessionalType {
  lawyer('lawyer', 'Lawyer'),
  notary('notary', 'Notary public'),
  surveyor('surveyor', 'Licensed surveyor'),
  valuer('valuer', 'Valuer');

  const ProfessionalType(this.key, this.label);
  final String key;
  final String label;

  static ProfessionalType parse(Object? raw) =>
      ProfessionalType.values.firstWhere((t) => t.key == raw, orElse: () => ProfessionalType.lawyer);
}

/// A lawyer, notary, surveyor or valuer in the directory (professionals/{id}).
/// Managed by admins; only active entries are shown to buyers.
class Professional {
  const Professional({
    required this.id,
    required this.name,
    required this.type,
    this.district = '',
    this.phone = '',
    this.email = '',
    this.about = '',
    this.active = true,
  });

  final String id;
  final String name;
  final ProfessionalType type;
  final String district;
  final String phone;
  final String email;
  final String about;
  final bool active;

  factory Professional.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Professional(
      id: doc.id,
      name: (d['name'] as String?) ?? '',
      type: ProfessionalType.parse(d['type']),
      district: (d['district'] as String?) ?? '',
      phone: (d['phone'] as String?) ?? '',
      email: (d['email'] as String?) ?? '',
      about: (d['about'] as String?) ?? '',
      active: d['active'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name.trim(),
    'type': type.key,
    'district': district,
    'phone': phone.trim(),
    'email': email.trim(),
    'about': about.trim(),
    'active': active,
  };
}
