# 🐝 دؤوب | Daoob

Daoob is a mobile platform connecting users with flexible work opportunities and expert consultations. Providers publish opportunities, seekers apply and deliver work, and everything from payment to ratings is handled inside the app.

Built with **Flutter** and **Firebase** over four Agile sprints for SWE 444 at King Saud University. 🏆 1st place at the College of Computer and Information Sciences Annual Showcase.

## Features

- **Three roles:** Seeker, Provider, and Admin, each with its own screens and permissions
- **Opportunities and applications:** providers publish opportunities, seekers browse and apply
- **Filters:** seekers filter opportunities by amount, deadline, and skills
- **Work delivery:** submit work, request revisions, and approve; previews are watermarked until approval
- **Chat:** conversations with image sharing
- **Payments and wallet:** card payments (Moyasar, 3-D Secure) and payout accounts
- **Ratings and reputation:** two-way ratings after approved work
- **Portfolio:** approved work can be shown in a public portfolio, with the provider's permission
- **Disputes and moderation:** admin review of disputes, provider verification, and account suspension
- **Notifications**

## Tech stack

Flutter · Dart · Firebase (Authentication, Cloud Firestore) · Moyasar payments

## Team

- Najd Alghanem ([@engelnajd](https://github.com/engelnajd))
- Lina Almarouti ([@LinaAlmarouti](https://github.com/LinaAlmarouti))
- Aldanah Al-thenyan ([@Aldanahth](https://github.com/Aldanahth))
- Sarah Aljbreen ([@sarahaljbreen870-dev](https://github.com/sarahaljbreen870-dev))
- Jumanah Alanazi ([@JumanahFar](https://github.com/JumanahFar))
- Yusra Al-helal ([@YusraAlhelal](https://github.com/YusraAlhelal))

## Running the project

This repository does not include Firebase configuration or payment keys.

1. Create your own Firebase project and add your own `lib/firebase_options.dart` (and the platform config files).
2. Set your own Moyasar publishable key in `lib/core/config/moyasar_config.dart`.
3. Run:

```
flutter pub get
flutter run
```
