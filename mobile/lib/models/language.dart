/// One language the app can show. [reviewed] is false until a native speaker has checked the translation.
class AppLanguage {
  const AppLanguage(this.code, this.nativeName, this.englishName, {this.ethiopic = false, this.reviewed = false});
  final String code;
  final String nativeName;
  final String englishName;
  final bool ethiopic;
  final bool reviewed;
}

/// The saved choice for one person. Held on the phone (language only) and on her case once she signs in.
class UserLanguagePreference {
  const UserLanguagePreference(this.code);
  final String code;
}

const kDefaultLanguage = 'en';

const kLanguages = <AppLanguage>[
  AppLanguage('en', 'English', 'English', reviewed: true),
  AppLanguage('am', 'አማርኛ', 'Amharic', ethiopic: true),
  AppLanguage('om', 'Afaan Oromoo', 'Afaan Oromo'),
  AppLanguage('ti', 'ትግርኛ', 'Tigrinya', ethiopic: true),
  AppLanguage('so', 'Soomaali', 'Somali'),
  AppLanguage('sw', 'Kiswahili', 'Swahili'),
];
