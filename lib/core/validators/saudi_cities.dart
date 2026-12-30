/// The cities of Saudi Arabia offered on the bank account form.
///
/// A Moyasar payout's destination carries the beneficiary's city in
/// English, as in Moyasar's own example (`"city": "Riyadh"`,
/// `"country": "SA"`). So the city is picked from this list, never
/// typed: the Arabic name is shown, the English one is saved.
class SaudiCities {
  SaudiCities._();

  /// English name (saved) -> Arabic name (shown).
  static const Map<String, String> all = {
    // Riyadh region
    'Riyadh': 'الرياض',
    'Al Kharj': 'الخرج',
    'Ad Diriyah': 'الدرعية',
    'Ad Dawadimi': 'الدوادمي',
    'Al Majmaah': 'المجمعة',
    'Al Quwayiyah': 'القويعية',
    'Wadi Ad Dawasir': 'وادي الدواسر',
    'Al Aflaj': 'الأفلاج',
    'Az Zulfi': 'الزلفي',
    'Shaqra': 'شقراء',
    'Afif': 'عفيف',
    'Al Muzahmiyah': 'المزاحمية',
    // Makkah region
    'Makkah': 'مكة المكرمة',
    'Jeddah': 'جدة',
    'Taif': 'الطائف',
    'Al Qunfudhah': 'القنفذة',
    'Al Lith': 'الليث',
    'Rabigh': 'رابغ',
    'Khulais': 'خليص',
    'Al Jumum': 'الجموم',
    'Turabah': 'تربة',
    'Ranyah': 'رنية',
    // Madinah region
    'Madinah': 'المدينة المنورة',
    'Yanbu': 'ينبع',
    'Al Ula': 'العلا',
    'Badr': 'بدر',
    'Khaybar': 'خيبر',
    'Al Hinakiyah': 'الحناكية',
    // Qassim region
    'Buraydah': 'بريدة',
    'Unaizah': 'عنيزة',
    'Ar Rass': 'الرس',
    'Al Mithnab': 'المذنب',
    'Al Bukayriyah': 'البكيرية',
    'Al Badai': 'البدائع',
    // Eastern Province
    'Dammam': 'الدمام',
    'Khobar': 'الخبر',
    'Dhahran': 'الظهران',
    'Al Ahsa': 'الأحساء',
    'Hofuf': 'الهفوف',
    'Al Mubarraz': 'المبرز',
    'Jubail': 'الجبيل',
    'Qatif': 'القطيف',
    'Hafar Al Batin': 'حفر الباطن',
    'Khafji': 'الخفجي',
    'Ras Tanura': 'رأس تنورة',
    'Abqaiq': 'بقيق',
    'Al Nairyah': 'النعيرية',
    // Asir region
    'Abha': 'أبها',
    'Khamis Mushait': 'خميس مشيط',
    'Bisha': 'بيشة',
    'An Namas': 'النماص',
    'Muhayil': 'محايل عسير',
    'Sarat Abidah': 'سراة عبيدة',
    'Tathlith': 'تثليث',
    'Ahad Rafidah': 'أحد رفيدة',
    // Tabuk region
    'Tabuk': 'تبوك',
    'Al Wajh': 'الوجه',
    'Duba': 'ضباء',
    'Tayma': 'تيماء',
    'Umluj': 'أملج',
    'Haql': 'حقل',
    // Hail region
    'Hail': 'حائل',
    'Baqaa': 'بقعاء',
    // Northern Borders
    'Arar': 'عرعر',
    'Rafha': 'رفحاء',
    'Turaif': 'طريف',
    // Jazan region
    'Jazan': 'جازان',
    'Sabya': 'صبيا',
    'Abu Arish': 'أبو عريش',
    'Samtah': 'صامطة',
    'Baish': 'بيش',
    'Farasan': 'فرسان',
    // Najran region
    'Najran': 'نجران',
    'Sharurah': 'شرورة',
    // Al Bahah region
    'Al Bahah': 'الباحة',
    'Baljurashi': 'بلجرشي',
    'Al Mandaq': 'المندق',
    // Al Jouf region
    'Sakaka': 'سكاكا',
    'Qurayyat': 'القريات',
    'Dumat Al Jandal': 'دومة الجندل',
  };

  /// English names, sorted by their Arabic name (the order shown).
  static final List<String> sorted = all.keys.toList()
    ..sort((a, b) => all[a]!.compareTo(all[b]!));

  /// [city] is one of the English names in [all].
  static bool isValid(String city) => all.containsKey(city.trim());

  /// The Arabic name to show for a saved [city], or the value itself.
  static String arabicOf(String city) => all[city.trim()] ?? city;
}
