import 'package:cloud_firestore/cloud_firestore.dart';

class ProviderModel {
  final String uid;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final DateTime dateOfBirth;
  final String identityType; // company / normalPerson / expert
  final int experience;
  final String professionalBackground;
  final List<String> fieldsOfExpertise;
  final String companyName;
  final String? verificationDocumentBase64;
  // Company only: the Commercial Registration number (String, 10
  // digits). Optional -- older Company accounts only have the CR image
  // in verificationDocumentBase64, and other types have none.
  final String? commercialRegistrationNumber;
  // pending / approved / rejected. A Normal Person is created as
  // 'approved'; a Company or Expert as 'pending' until an Admin reviews
  // their document. A missing value (older accounts) reads as approved.
  final String verificationStatus;
  final double rating;
  final String avatarAsset;

  ProviderModel({
    required this.uid,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.dateOfBirth,
    required this.identityType,
    this.experience = 0,
    this.professionalBackground = '',
    this.fieldsOfExpertise = const [],
    this.companyName = '',
    this.verificationDocumentBase64,
    this.commercialRegistrationNumber,
    this.verificationStatus = 'approved',
    this.rating = 0.0,
    this.avatarAsset = '',
  });

  factory ProviderModel.fromMap(Map<String, dynamic> map, String uid) {
    return ProviderModel(
      uid: uid,
      firstName: map['firstName'] ?? '',
      lastName: map['lastName'] ?? '',
      email: map['email'] ?? '',
      phone: map['phone'] ?? '',
      dateOfBirth: (map['dateOfBirth'] as Timestamp).toDate(),
      identityType: map['identityType'] ?? 'normalPerson',
      experience: map['experience'] ?? 0,
      professionalBackground: map['professionalBackground'] ?? '',
      // Old accounts saved a single field as a String under
      // 'fieldOfExpertise', so fall back to it if the new list is missing.
      fieldsOfExpertise: map['fieldsOfExpertise'] != null
          ? List<String>.from(map['fieldsOfExpertise'])
          : ((map['fieldOfExpertise'] ?? '') as String).isEmpty
          ? []
          : [map['fieldOfExpertise'] as String],
      companyName: map['companyName'] ?? '',
      verificationDocumentBase64: map['verificationDocumentBase64'],
      commercialRegistrationNumber:
          map['commercialRegistrationNumber'] is String
              ? map['commercialRegistrationNumber'] as String
              : null,
      verificationStatus: map['verificationStatus'] ?? 'approved',
      rating: (map['rating'] ?? 0.0).toDouble(),
      avatarAsset: map['avatarAsset'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
      'phone': phone,
      'dateOfBirth': dateOfBirth,
      'identityType': identityType,
      'experience': experience,
      'professionalBackground': professionalBackground,
      'fieldsOfExpertise': fieldsOfExpertise,
      'companyName': companyName,
      'verificationDocumentBase64': verificationDocumentBase64,
      // Only written when there is a number. Screens that rebuild this
      // model without it (e.g. editing the account) then leave the
      // stored number untouched instead of clearing it.
      if (commercialRegistrationNumber != null &&
          commercialRegistrationNumber!.isNotEmpty)
        'commercialRegistrationNumber': commercialRegistrationNumber,
      'verificationStatus': verificationStatus,
      'rating': rating,
      'avatarAsset': avatarAsset,
    };
  }

  /// Verified by an Admin (or a Normal Person, who needs no review).
  /// Only a verified Provider can create opportunities.
  bool get isVerified => verificationStatus == 'approved';
  bool get isPendingVerification => verificationStatus == 'pending';
  bool get isVerificationRejected => verificationStatus == 'rejected';
}
