import 'package:cloud_firestore/cloud_firestore.dart';

class SeekerModel {
  final String uid;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final DateTime dateOfBirth;
  final List<String> skills;
  final List<String> availableDays;
  final String timePeriod;
  final int weeklyHours;
  final List<String> portfolio;
  final double rating;
  final String avatarAsset;

  SeekerModel({
    required this.uid,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.dateOfBirth,
    this.skills = const [],
    this.availableDays = const [],
    this.timePeriod = '',
    this.weeklyHours = 0,
    this.portfolio = const [],
    this.rating = 0.0,
    this.avatarAsset = '',
  });

  factory SeekerModel.fromMap(Map<String, dynamic> map, String uid) {
    return SeekerModel(
      uid: uid,
      firstName: map['firstName'] ?? '',
      lastName: map['lastName'] ?? '',
      email: map['email'] ?? '',
      phone: map['phone'] ?? '',
      dateOfBirth: (map['dateOfBirth'] as Timestamp).toDate(),
      skills: List<String>.from(map['skills'] ?? []),
      availableDays: List<String>.from(map['availableDays'] ?? []),
      timePeriod: map['timePeriod'] ?? '',
      weeklyHours: map['weeklyHours'] ?? 0,
      portfolio: List<String>.from(map['portfolio'] ?? []),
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
      'skills': skills,
      'availableDays': availableDays,
      'timePeriod': timePeriod,
      'weeklyHours': weeklyHours,
      'portfolio': portfolio,
      'rating': rating,
      'avatarAsset': avatarAsset,
    };
  }
}
