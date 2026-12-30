/// Moyasar settings.
///
/// Only the PUBLISHABLE key lives here: it is meant to be inside the app.
/// The SECRET key is never written in code. For the demo it is read from
/// Firestore (config/moyasar), see PaymentService.
class MoyasarConfig {
  MoyasarConfig._();

  static const String publishableKey = 'pk_test_vdX1KrFL3aLdNQEHKc7y5NB5zU5DYnJM1Qi9KVEA';
  static const String currency = 'SAR';
  static const String apiBase = 'https://api.moyasar.com/v1';
}