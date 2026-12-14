/// App-wide configuration and translation strings.
class AppConfig {
  /// Override at build time:
  /// flutter build apk --dart-define=API_BASE_URL=https://your-service.up.railway.app/api/v1
  static const apiBase = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://zupick-production.up.railway.app/api/v1',
  );
  static const brand = 'zupick';
  static const version = '1.2.0';
  static const telegramFallback = 'https://t.me/zupick_official';

  /// Website origin derived from the API base (drops the /api/v1 suffix).
  static String get webBase => apiBase.replaceFirst(RegExp(r'/api/v1/?$'), '');
}

class LangOption {
  final String code;
  final String native;
  final String english;
  final String sample;
  const LangOption(this.code, this.native, this.english, this.sample);
}

const languages = <LangOption>[
  LangOption('en', 'English', 'English', 'Select your preferred language'),
  LangOption('hi', 'हिन्दी', 'Hindi', 'अपनी पसंदीदा भाषा चुनें'),
  LangOption('mr', 'मराठी', 'Marathi', 'तुमची आवडती भाषा निवडा'),
  LangOption('kn', 'ಕನ್ನಡ', 'Kannada', 'ನಿಮ್ಮ ಇಷ್ಟದ ಭಾಷೆಯನ್ನು ಆಯ್ಕೆಮಾಡಿ'),
  LangOption('te', 'తెలుగు', 'Telugu', 'మీకు నచ్చిన భాషను ఎంచుకోండి'),
];

class L {
  final String code;
  L(this.code);

  static L of(String? code) => L(code ?? 'en');

  String _t(String key) {
    final map = _strings[code] ?? _strings['en']!;
    return map[key] ?? _strings['en']![key] ?? key;
  }

  String get home => _t('home');
  String get subscription => _t('subscription');
  String get history => _t('history');
  String get earnings => _t('earnings');
  String get settings => _t('settings');
  String get smartHelp => _t('smartHelp');
  String get autoAccept => _t('autoAccept');
  String get activatePass => _t('activatePass');
  String get goodMorning => _t('goodMorning');
  String get goodAfternoon => _t('goodAfternoon');
  String get goodEvening => _t('goodEvening');
  String get platforms => _t('platforms');
  String get saveSettings => _t('saveSettings');
  String get autoReject => _t('autoReject');
  String get minFare => _t('minFare');
  String get maxFare => _t('maxFare');
  String get maxPickup => _t('maxPickup');
  String get includeAreas => _t('includeAreas');
  String get excludeAreas => _t('excludeAreas');
  String get choosePlan => _t('choosePlan');
  String get mySubscriptions => _t('mySubscriptions');
  String get payNow => _t('payNow');
  String get active => _t('active');
  String get expired => _t('expired');
  String get login => _t('login');
  String get createAccount => _t('createAccount');
  String get logout => _t('logout');
  String get fullName => _t('fullName');
  String get mobile => _t('mobile');
  String get password => _t('password');
  String get emailOptional => _t('emailOptional');
  String get referralOptional => _t('referralOptional');
  String get language => _t('language');
  String get accessibility => _t('accessibility');
  String get enable => _t('enable');
  String get noHistory => _t('noHistory');
  String get accepted => _t('accepted');
  String get rejected => _t('rejected');
  String get all => _t('all');
  String get referralCode => _t('referralCode');
  String get shareInvite => _t('shareInvite');
  String get totalEarned => _t('totalEarned');
  String get friendsJoined => _t('friendsJoined');
  String get noPass => _t('noPass');
  String get buyPass => _t('buyPass');
  String get passActive => _t('passActive');
  String get passExpired => _t('passExpired');
  String get orders => _t('orders');
  String get support => _t('support');
  String get send => _t('send');
  String get coupon => _t('coupon');
  String get apply => _t('apply');
  String get total => _t('total');
  String get continueText => _t('continueText');

  static const _strings = <String, Map<String, String>>{
    'en': {
      'home': 'Home', 'subscription': 'Pass', 'history': 'History', 'earnings': 'Earning',
      'settings': 'Settings', 'smartHelp': 'Smart Help', 'autoAccept': 'Auto Accept',
      'activatePass': 'Activate Pass', 'goodMorning': 'Good morning', 'goodAfternoon': 'Good afternoon',
      'goodEvening': 'Good evening', 'platforms': 'Platforms', 'saveSettings': 'Save settings',
      'autoReject': 'Auto Reject', 'minFare': 'Min fare', 'maxFare': 'Max fare',
      'maxPickup': 'Max pickup', 'includeAreas': 'Include areas', 'excludeAreas': 'Exclude areas',
      'choosePlan': 'Choose your plan', 'mySubscriptions': 'My subscriptions', 'payNow': 'Pay now',
      'active': 'Active', 'expired': 'Expired', 'login': 'Login', 'createAccount': 'Create account',
      'logout': 'Logout', 'fullName': 'Full name', 'mobile': 'Mobile number', 'password': 'Password',
      'emailOptional': 'Email (optional)', 'referralOptional': 'Referral code (optional)',
      'language': 'Language', 'accessibility': 'Accessibility service', 'enable': 'Enable',
      'noHistory': 'No rides yet', 'accepted': 'Accepted', 'rejected': 'Rejected', 'all': 'All',
      'referralCode': 'Referral code', 'shareInvite': 'Share invite', 'totalEarned': 'Total earned',
      'friendsJoined': 'Friends joined', 'noPass': 'No active pass', 'buyPass': 'Buy pass',
      'passActive': 'Pass active', 'passExpired': 'Pass expired', 'orders': 'My orders',
      'support': 'Support', 'send': 'Send', 'coupon': 'Coupon code', 'apply': 'Apply',
      'total': 'Total', 'continueText': 'Continue',
    },
    'hi': {
      'home': 'होम', 'subscription': 'पास', 'history': 'हिस्ट्री', 'earnings': 'कमाई',
      'settings': 'सेटिंग', 'smartHelp': 'स्मार्ट हेल्प', 'autoAccept': 'ऑटो एक्सेप्ट',
      'activatePass': 'पास एक्टिवेट करें', 'goodMorning': 'सुप्रभात', 'goodAfternoon': 'नमस्ते',
      'goodEvening': 'शुभ संध्या', 'platforms': 'प्लेटफॉर्म', 'saveSettings': 'सेटिंग सेव करें',
      'autoReject': 'ऑटो रिजेक्ट', 'minFare': 'कम से कम किराया', 'maxFare': 'ज़्यादा से ज़्यादा किराया',
      'maxPickup': 'पिकअप दूरी', 'includeAreas': 'इलाके शामिल करें', 'excludeAreas': 'इलाके हटाएं',
      'choosePlan': 'अपना प्लान चुनें', 'mySubscriptions': 'मेरे सब्सक्रिप्शन', 'payNow': 'अभी भुगतान करें',
      'active': 'एक्टिव', 'expired': 'खत्म', 'login': 'लॉगिन', 'createAccount': 'अकाउंट बनाएं',
      'logout': 'लॉगआउट', 'fullName': 'पूरा नाम', 'mobile': 'मोबाइल नंबर', 'password': 'पासवर्ड',
      'emailOptional': 'ईमेल (वैकल्पिक)', 'referralOptional': 'रेफरल कोड (वैकल्पिक)',
      'language': 'भाषा', 'accessibility': 'एक्सेसिबिलिटी सर्विस', 'enable': 'चालू करें',
      'noHistory': 'अभी कोई राइड नहीं', 'accepted': 'एक्सेप्ट', 'rejected': 'रिजेक्ट', 'all': 'सभी',
      'referralCode': 'रेफरल कोड', 'shareInvite': 'इनवाइट भेजें', 'totalEarned': 'कुल कमाई',
      'friendsJoined': 'दोस्त जुड़े', 'noPass': 'कोई पास एक्टिव नहीं', 'buyPass': 'पास खरीदें',
      'passActive': 'पास एक्टिव', 'passExpired': 'पास खत्म', 'orders': 'मेरे ऑर्डर',
      'support': 'सपोर्ट', 'send': 'भेजें', 'coupon': 'कूपन कोड', 'apply': 'लगाएं',
      'total': 'कुल', 'continueText': 'आगे बढ़ें',
    },
    'mr': {
      'home': 'होम', 'subscription': 'पास', 'history': 'हिस्ट्री', 'earnings': 'कमाई',
      'settings': 'सेटिंग', 'smartHelp': 'स्मार्ट हेल्प', 'autoAccept': 'ऑटो एक्सेप्ट',
      'activatePass': 'पास सक्रिय करा', 'goodMorning': 'सुप्रभात', 'goodAfternoon': 'नमस्कार',
      'goodEvening': 'शुभ संध्याकाळ', 'platforms': 'प्लॅटफॉर्म', 'saveSettings': 'सेटिंग जतन करा',
      'autoReject': 'ऑटो रिजेक्ट', 'minFare': 'किमान भाडे', 'maxFare': 'कमाल भाडे',
      'maxPickup': 'पिकअप अंतर', 'includeAreas': 'भाग समाविष्ट', 'excludeAreas': 'भाग वगळा',
      'choosePlan': 'तुमचा प्लॅन निवडा', 'mySubscriptions': 'माझे सबस्क्रिप्शन', 'payNow': 'आता पैसे द्या',
      'active': 'सक्रिय', 'expired': 'संपले', 'login': 'लॉगिन', 'createAccount': 'खाते तयार करा',
      'logout': 'लॉगआउट', 'fullName': 'पूर्ण नाव', 'mobile': 'मोबाइल नंबर', 'password': 'पासवर्ड',
      'emailOptional': 'ईमेल (ऐच्छिक)', 'referralOptional': 'रेफरल कोड (ऐच्छिक)',
      'language': 'भाषा', 'accessibility': 'अ‍ॅक्सेसिबिलिटी सेवा', 'enable': 'सुरू करा',
      'noHistory': 'अजून राइड नाही', 'accepted': 'स्वीकार', 'rejected': 'नाकारले', 'all': 'सर्व',
      'referralCode': 'रेफरल कोड', 'shareInvite': 'आमंत्रण पाठवा', 'totalEarned': 'एकूण कमाई',
      'friendsJoined': 'मित्र जोडले', 'noPass': 'पास सक्रिय नाही', 'buyPass': 'पास खरेदी करा',
      'passActive': 'पास सक्रिय', 'passExpired': 'पास संपले', 'orders': 'माझे ऑर्डर',
      'support': 'सपोर्ट', 'send': 'पाठवा', 'coupon': 'कूपन कोड', 'apply': 'लागू करा',
      'total': 'एकूण', 'continueText': 'पुढे',
    },
    'kn': {
      'home': 'ಹೋಮ್', 'subscription': 'ಪಾಸ್', 'history': 'ಇತಿಹಾಸ', 'earnings': 'ಗಳಿಕೆ',
      'settings': 'ಸೆಟ್ಟಿಂಗ್ಸ್', 'smartHelp': 'ಸ್ಮಾರ್ಟ್ ಸಹಾಯ', 'autoAccept': 'ಆಟೋ ಸ್ವೀಕಾರ',
      'activatePass': 'ಪಾಸ್ ಸಕ್ರಿಯಗೊಳಿಸಿ', 'goodMorning': 'ಶುಭೋದಯ', 'goodAfternoon': 'ನಮಸ್ಕಾರ',
      'goodEvening': 'ಶುಭ ಸಂಜೆ', 'platforms': 'ಪ್ಲಾಟ್‌ಫಾರ್ಮ್‌ಗಳು', 'saveSettings': 'ಸೆಟ್ಟಿಂಗ್ಸ್ ಉಳಿಸಿ',
      'autoReject': 'ಆಟೋ ತಿರಸ್ಕರಿಸು', 'minFare': 'ಕನಿಷ್ಠ ದರ', 'maxFare': 'ಗರಿಷ್ಠ ದರ',
      'maxPickup': 'ಪಿಕಪ್ ದೂರ', 'includeAreas': 'ಪ್ರದೇಶ ಸೇರಿಸಿ', 'excludeAreas': 'ಪ್ರದೇಶ ತೆಗೆದುಹಾಕಿ',
      'choosePlan': 'ನಿಮ್ಮ ಪ್ಲಾನ್ ಆಯ್ಕೆಮಾಡಿ', 'mySubscriptions': 'ನನ್ನ ಚಂದಾದಾರಿಕೆ', 'payNow': 'ಈಗ ಪಾವತಿಸಿ',
      'active': 'ಸಕ್ರಿಯ', 'expired': 'ಮುಗಿದಿದೆ', 'login': 'ಲಾಗಿನ್', 'createAccount': 'ಖಾತೆ ತೆರೆಯಿರಿ',
      'logout': 'ಲಾಗ್ ಔಟ್', 'fullName': 'ಪೂರ್ಣ ಹೆಸರು', 'mobile': 'ಮೊಬೈಲ್ ಸಂಖ್ಯೆ', 'password': 'ಪಾಸ್‌ವರ್ಡ್',
      'emailOptional': 'ಇಮೇಲ್ (ಐಚ್ಛಿಕ)', 'referralOptional': 'ರೆಫರಲ್ ಕೋಡ್ (ಐಚ್ಛಿಕ)',
      'language': 'ಭಾಷೆ', 'accessibility': 'ಆಕ್ಸೆಸಿಬಿಲಿಟಿ ಸೇವೆ', 'enable': 'ಆನ್ ಮಾಡಿ',
      'noHistory': 'ಇನ್ನೂ ರೈಡ್ ಇಲ್ಲ', 'accepted': 'ಸ್ವೀಕರಿಸಲಾಗಿದೆ', 'rejected': 'ತಿರಸ್ಕರಿಸಲಾಗಿದೆ', 'all': 'ಎಲ್ಲಾ',
      'referralCode': 'ರೆಫರಲ್ ಕೋಡ್', 'shareInvite': 'ಆಹ್ವಾನ ಹಂಚಿಕೊಳ್ಳಿ', 'totalEarned': 'ಒಟ್ಟು ಗಳಿಕೆ',
      'friendsJoined': 'ಸ್ನೇಹಿತರು ಸೇರಿದ್ದಾರೆ', 'noPass': 'ಪಾಸ್ ಸಕ್ರಿಯವಿಲ್ಲ', 'buyPass': 'ಪಾಸ್ ಖರೀದಿಸಿ',
      'passActive': 'ಪಾಸ್ ಸಕ್ರಿಯ', 'passExpired': 'ಪಾಸ್ ಮುಗಿದಿದೆ', 'orders': 'ನನ್ನ ಆರ್ಡರ್',
      'support': 'ಸಹಾಯ', 'send': 'ಕಳುಹಿಸಿ', 'coupon': 'ಕೂಪನ್ ಕೋಡ್', 'apply': 'ಅನ್ವಯಿಸಿ',
      'total': 'ಒಟ್ಟು', 'continueText': 'ಮುಂದುವರಿಸಿ',
    },
    'te': {
      'home': 'హోమ్', 'subscription': 'పాస్', 'history': 'హిస్టరీ', 'earnings': 'ఆదాయం',
      'settings': 'సెట్టింగ్‌లు', 'smartHelp': 'స్మార్ట్ సహాయం', 'autoAccept': 'ఆటో యాక్సెప్ట్',
      'activatePass': 'పాస్ యాక్టివేట్ చేయండి', 'goodMorning': 'శుభోదయం', 'goodAfternoon': 'నమస్కారం',
      'goodEvening': 'శుభ సాయంత్రం', 'platforms': 'ప్లాట్‌ఫారమ్‌లు', 'saveSettings': 'సెట్టింగ్‌లు సేవ్ చేయండి',
      'autoReject': 'ఆటో రిజెక్ట్', 'minFare': 'కనీస ఛార్జీ', 'maxFare': 'గరిష్ఠ ఛార్జీ',
      'maxPickup': 'పికప్ దూరం', 'includeAreas': 'ప్రాంతాలు చేర్చండి', 'excludeAreas': 'ప్రాంతాలు తీసివేయండి',
      'choosePlan': 'మీ ప్లాన్ ఎంచుకోండి', 'mySubscriptions': 'నా సబ్‌స్క్రిప్షన్‌లు', 'payNow': 'ఇప్పుడు చెల్లించండి',
      'active': 'యాక్టివ్', 'expired': 'ముగిసింది', 'login': 'లాగిన్', 'createAccount': 'ఖాతా సృష్టించండి',
      'logout': 'లాగ్ అవుట్', 'fullName': 'పూర్తి పేరు', 'mobile': 'మొబైల్ నంబర్', 'password': 'పాస్‌వర్డ్',
      'emailOptional': 'ఇమెయిల్ (ఐచ్ఛికం)', 'referralOptional': 'రెఫరల్ కోడ్ (ఐచ్ఛికం)',
      'language': 'భాష', 'accessibility': 'యాక్సెసిబిలిటీ సేవ', 'enable': 'ఆన్ చేయండి',
      'noHistory': 'ఇంకా రైడ్‌లు లేవు', 'accepted': 'ఆమోదించారు', 'rejected': 'తిరస్కరించారు', 'all': 'అన్నీ',
      'referralCode': 'రెఫరల్ కోడ్', 'shareInvite': 'ఇన్వైట్ పంచుకోండి', 'totalEarned': 'మొత్తం ఆదాయం',
      'friendsJoined': 'స్నేహితులు చేరారు', 'noPass': 'పాస్ యాక్టివ్ లేదు', 'buyPass': 'పాస్ కొనండి',
      'passActive': 'పాస్ యాక్టివ్', 'passExpired': 'పాస్ ముగిసింది', 'orders': 'నా ఆర్డర్లు',
      'support': 'సహాయం', 'send': 'పంపండి', 'coupon': 'కూపన్ కోడ్', 'apply': 'వర్తించు',
      'total': 'మొత్తం', 'continueText': 'కొనసాగించండి',
    },
  };
}
