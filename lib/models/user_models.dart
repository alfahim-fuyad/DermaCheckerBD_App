/// User + profile models (`/api/auth/me/`, `/api/auth/signup/`).
library;

import '../core/utils/parse.dart';

class PatientProfile {
  const PatientProfile({
    this.phone = '',
    this.sex = '',
    this.age,
    this.location = '',
  });

  final String phone;
  final String sex;
  final int? age;
  final String location;

  factory PatientProfile.fromJson(dynamic json) {
    if (json is! Map) return const PatientProfile();
    return PatientProfile(
      phone: (json['phone'] ?? '').toString(),
      sex: (json['sex'] ?? '').toString(),
      age: json['age'] is int ? json['age'] as int : null,
      location: (json['location'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'phone': phone,
        'sex': sex,
        'age': age,
        'location': location,
      };
}

class DCUser {
  const DCUser({
    required this.id,
    this.username = '',
    this.email = '',
    this.firstName = '',
    this.lastName = '',
    this.profile = const PatientProfile(),
    this.isStaff = false,
  });

  final int id;
  final String username;
  final String email;
  final String firstName;
  final String lastName;
  final PatientProfile profile;

  /// Staff flag parsed from GET /api/auth/me/ (`is_staff` / `is_superuser` /
  /// `role` — the website's authorized doctors and administrators). Defaults
  /// to false when the backend omits it, which only hides the staff-only
  /// Doctor Panel entries; it never grants any authority by itself.
  final bool isStaff;

  bool get isDoctorOrAdmin => isStaff;

  /// Display name: first + last, falling back to the username.
  String get displayName {
    final name = '${firstName} ${lastName}'.trim();
    return name.isEmpty ? username : name;
  }

  /// Initials for the avatar circle ("AF" for "Al Fahim").
  String get initials {
    final name = displayName.trim();
    if (name.isEmpty) return '?';
    final parts =
        name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return (parts[0][0] + parts[1][0]).toUpperCase();
    }
    return name.substring(0, 1).toUpperCase();
  }

  factory DCUser.fromJson(dynamic json) {
    if (json is! Map) {
      return const DCUser(id: 0);
    }
    final role = (json['role'] ?? '').toString().toLowerCase();
    return DCUser(
      id: asInt(json['id']),
      username: (json['username'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      firstName: (json['first_name'] ?? '').toString(),
      lastName: (json['last_name'] ?? '').toString(),
      profile: PatientProfile.fromJson(json['profile']),
      isStaff: json['is_staff'] == true ||
          json['is_superuser'] == true ||
          role == 'staff' ||
          role == 'doctor' ||
          role == 'admin',
    );
  }
}
