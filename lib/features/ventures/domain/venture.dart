import 'package:equatable/equatable.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/utils/validators.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// What kind of organisation a student runs.
enum VentureType {
  venture('Venture'),
  ngo('NGO'),
  business('Business'),
  other('Other');

  const VentureType(this.label);

  final String label;
}

/// The sectors a venture can be filed under.
abstract final class VentureCategories {
  static const List<String> all = [
    'Agriculture',
    'Creative & Media',
    'Education',
    'Energy & Environment',
    'Fashion & Beauty',
    'Finance',
    'Food & Hospitality',
    'Health',
    'Retail & E-commerce',
    'Social Impact',
    'Technology',
    'Transport & Logistics',
    'Other',
  ];
}

/// The short form of a venture, shown on its owner's profile.
class VentureSummary extends Equatable {
  const VentureSummary({
    required this.id,
    required this.name,
    required this.type,
  });

  final String id;
  final String name;
  final VentureType type;

  @override
  List<Object?> get props => [id, name, type];
}

/// A venture, NGO or business run by a student.
class Venture extends Equatable {
  const Venture({
    required this.id,
    required this.owner,
    required this.name,
    required this.type,
    required this.category,
    required this.description,
    required this.createdAt,
    this.mission = '',
    this.location = '',
    this.website,
    this.email,
    this.phone,
    this.yearEstablished,
    this.socialLinks = const [],
  });

  final String id;
  final UserSummary owner;
  final String name;
  final VentureType type;
  final String category;
  final String description;
  final DateTime createdAt;
  final String mission;
  final String location;
  final String? website;
  final String? email;
  final String? phone;
  final int? yearEstablished;
  final List<String> socialLinks;

  VentureSummary toSummary() {
    return VentureSummary(id: id, name: name, type: type);
  }

  @override
  List<Object?> get props => [
    id,
    owner,
    name,
    type,
    category,
    description,
    createdAt,
    mission,
    location,
    website,
    email,
    phone,
    yearEstablished,
    socialLinks,
  ];
}

/// The venture form's values, as typed. Name, type, category and description
/// are required; everything else is optional.
class VentureDraft extends Equatable {
  const VentureDraft({
    this.name = '',
    this.type,
    this.category,
    this.description = '',
    this.mission = '',
    this.location = '',
    this.website = '',
    this.email = '',
    this.phone = '',
    this.yearEstablished = '',
    this.socialLinks = const [],
  });

  final String name;
  final VentureType? type;
  final String? category;
  final String description;
  final String mission;
  final String location;
  final String website;
  final String email;
  final String phone;
  final String yearEstablished;
  final List<String> socialLinks;

  static final RegExp _phonePattern = RegExp(r'^\+?[0-9 ()-]{7,20}$');
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// Field-by-field error messages for [now]. Empty when the draft is valid.
  Map<VentureField, String> errors({required DateTime now}) {
    final errors = <VentureField, String>{};
    final name = this.name.trim();
    if (name.isEmpty) {
      errors[VentureField.name] = "Enter your venture's name.";
    } else if (name.length > AppConfig.ventureNameMaxLength) {
      errors[VentureField.name] =
          'Keep the name to ${AppConfig.ventureNameMaxLength} characters.';
    }
    if (type == null) {
      errors[VentureField.type] = 'Choose what kind of venture this is.';
    }
    if (category == null || !VentureCategories.all.contains(category)) {
      errors[VentureField.category] = 'Choose a category.';
    }
    final description = this.description.trim();
    if (description.isEmpty) {
      errors[VentureField.description] = 'Describe what it does.';
    } else if (description.length > AppConfig.ventureDescriptionMaxLength) {
      errors[VentureField.description] =
          'Keep the description to '
          '${AppConfig.ventureDescriptionMaxLength} characters.';
    }
    if (mission.trim().length > AppConfig.ventureMissionMaxLength) {
      errors[VentureField.mission] =
          'Keep the mission to ${AppConfig.ventureMissionMaxLength} '
          'characters.';
    }
    if (website.trim().isNotEmpty &&
        Validators.normalizeLink(website.trim()) == null) {
      errors[VentureField.website] = 'Enter a valid link, like example.com.';
    }
    if (email.trim().isNotEmpty && !_emailPattern.hasMatch(email.trim())) {
      errors[VentureField.email] = 'Enter a valid email address.';
    }
    if (phone.trim().isNotEmpty && !_phonePattern.hasMatch(phone.trim())) {
      errors[VentureField.phone] = 'Enter a valid phone number.';
    }
    final year = yearEstablished.trim();
    if (year.isNotEmpty) {
      final parsed = int.tryParse(year);
      if (parsed == null || parsed < 1900 || parsed > now.year) {
        errors[VentureField.yearEstablished] =
            'Enter a year between 1900 and ${now.year}.';
      }
    }
    if (socialLinks.length > AppConfig.maxVentureSocialLinks) {
      errors[VentureField.socialLinks] =
          'Add up to ${AppConfig.maxVentureSocialLinks} links.';
    } else if (socialLinks.any(
      (link) => Validators.normalizeLink(link) == null,
    )) {
      errors[VentureField.socialLinks] = 'One of the links is not valid.';
    }
    return errors;
  }

  VentureDraft copyWith({
    String? name,
    VentureType? type,
    String? category,
    String? description,
    String? mission,
    String? location,
    String? website,
    String? email,
    String? phone,
    String? yearEstablished,
    List<String>? socialLinks,
  }) {
    return VentureDraft(
      name: name ?? this.name,
      type: type ?? this.type,
      category: category ?? this.category,
      description: description ?? this.description,
      mission: mission ?? this.mission,
      location: location ?? this.location,
      website: website ?? this.website,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      yearEstablished: yearEstablished ?? this.yearEstablished,
      socialLinks: socialLinks ?? this.socialLinks,
    );
  }

  @override
  List<Object?> get props => [
    name,
    type,
    category,
    description,
    mission,
    location,
    website,
    email,
    phone,
    yearEstablished,
    socialLinks,
  ];
}

/// The fields of the venture form, for reporting errors against.
enum VentureField {
  name,
  type,
  category,
  description,
  mission,
  website,
  email,
  phone,
  yearEstablished,
  socialLinks,
}
