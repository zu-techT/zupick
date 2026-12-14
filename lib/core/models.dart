class Json {
  static String s(dynamic v, [String fallback = '']) => v is String ? v : fallback;
  static int i(dynamic v, [int fallback = 0]) => v is num ? v.toInt() : int.tryParse('$v') ?? fallback;
  static double? d(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  static DateTime? dt(dynamic v) => v is String ? DateTime.tryParse(v) : null;
}

class PlanItem {
  final String platform;
  final String code;
  final int days;
  final String label;
  final int price;
  final int mrp;
  final String? badge;

  const PlanItem({
    required this.platform,
    required this.code,
    required this.days,
    required this.label,
    required this.price,
    required this.mrp,
    this.badge,
  });

  factory PlanItem.fromJson(Map<String, dynamic> j) => PlanItem(
        platform: Json.s(j['platform']),
        code: Json.s(j['code']),
        days: Json.i(j['days']),
        label: Json.s(j['label'], 'Pass'),
        price: Json.i(j['price']),
        mrp: Json.i(j['mrp'], Json.i(j['price'])),
        badge: j['badge'] is String && (j['badge'] as String).isNotEmpty ? j['badge'] as String : null,
      );

  String get perDay => days <= 1 ? 'per day' : '₹${(price / days).round()} / day';
}

class SubscriptionInfo {
  final String platform;
  final bool active;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final int msLeft;

  const SubscriptionInfo({
    required this.platform,
    required this.active,
    this.startsAt,
    this.endsAt,
    required this.msLeft,
  });

  factory SubscriptionInfo.fromJson(Map<String, dynamic> j) => SubscriptionInfo(
        platform: Json.s(j['platform']),
        active: j['active'] == true,
        startsAt: Json.dt(j['startsAt']),
        endsAt: Json.dt(j['endsAt']),
        msLeft: Json.i(j['msLeft']),
      );
}

class UserProfile {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String language;
  final String referralCode;

  const UserProfile({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    required this.language,
    required this.referralCode,
  });

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        id: Json.s(j['id']),
        name: Json.s(j['name'], 'Captain'),
        phone: Json.s(j['phone']),
        email: Json.s(j['email']),
        language: Json.s(j['language'], 'en'),
        referralCode: Json.s(j['referralCode']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'email': email,
        'language': language,
        'referralCode': referralCode,
      };
}

class AccountData {
  final UserProfile user;
  final List<SubscriptionInfo> subscriptions;
  final int activePasses;
  final num earnings;

  const AccountData({
    required this.user,
    required this.subscriptions,
    required this.activePasses,
    required this.earnings,
  });

  factory AccountData.fromJson(Map<String, dynamic> j) => AccountData(
        user: UserProfile.fromJson((j['user'] as Map?)?.cast<String, dynamic>() ?? {}),
        subscriptions: ((j['subscriptions'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => SubscriptionInfo.fromJson(e.cast<String, dynamic>()))
            .toList(),
        activePasses: Json.i(j['activePasses']),
        earnings: j['earnings'] is num ? j['earnings'] as num : 0,
      );

  SubscriptionInfo? subFor(String platform) {
    for (final s in subscriptions) {
      if (s.platform == platform) return s;
    }
    return null;
  }

  bool hasPass(String platform) {
    final s = subFor(platform);
    return s != null && s.active && (s.endsAt?.isAfter(DateTime.now()) ?? false);
  }

  bool get hasAnyPass => PlatformIds.all.any(hasPass);
}

class PlatformIds {
  static const rapido = 'rapido';
  static const uber = 'uber';
  static const porter = 'porter';
  static const all = [rapido, uber, porter];
}

class ConfigData {
  final String upiId;
  final String upiName;
  final String paymentsMode;
  final String? razorpayKeyId;
  final String appVersion;
  final String apkUrl;
  final String whatsNew;
  final String supportTelegram;
  final String supportEmail;
  final String? announcement;
  final List<String> platforms;
  final List<PlanItem> plans;

  const ConfigData({
    required this.upiId,
    required this.upiName,
    required this.paymentsMode,
    required this.razorpayKeyId,
    required this.appVersion,
    required this.apkUrl,
    required this.whatsNew,
    required this.supportTelegram,
    required this.supportEmail,
    required this.announcement,
    required this.platforms,
    required this.plans,
  });

  factory ConfigData.fromJson(Map<String, dynamic> j) {
    final upi = (j['upi'] as Map?)?.cast<String, dynamic>() ?? {};
    final support = (j['support'] as Map?)?.cast<String, dynamic>() ?? {};
    final app = (j['app'] as Map?)?.cast<String, dynamic>() ?? {};
    final payments = (j['payments'] as Map?)?.cast<String, dynamic>() ?? {};
    return ConfigData(
      upiId: Json.s(upi['id'], 'zupick@ybl'),
      upiName: Json.s(upi['name'], 'ZUPICK'),
      paymentsMode: Json.s(payments['mode'], 'mock'),
      razorpayKeyId: payments['razorpayKeyId'] is String ? payments['razorpayKeyId'] as String : null,
      appVersion: Json.s(app['version'], '1.0.0'),
      apkUrl: Json.s(app['apkUrl']),
      whatsNew: Json.s(app['whatsNew']),
      supportTelegram: Json.s(support['telegram'], 'https://t.me/zupick_official'),
      supportEmail: Json.s(support['email'], 'support@zupick.app'),
      announcement: j['announcement'] is String ? j['announcement'] as String : null,
      platforms: ((j['platforms'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Json.s(e['id']))
          .where((e) => e.isNotEmpty)
          .toList(),
      plans: ((j['plans'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => PlanItem.fromJson(e.cast<String, dynamic>()))
          .toList(),
    );
  }

  List<PlanItem> plansFor(String platform) {
    final list = plans.where((p) => p.platform == platform).toList()
      ..sort((a, b) => a.days.compareTo(b.days));
    return list;
  }

  bool get razorpayReady => (razorpayKeyId ?? '').isNotEmpty;
}

class OrderData {
  final String id;
  final String platform;
  final String planCode;
  final int days;
  final int amount;
  final int discount;
  final int total;
  final String status;
  final String? method;
  final String? utr;
  final DateTime? createdAt;
  final String checkoutUrl;
  final String upiIntent;
  final String? razorpayOrderId;
  final String? razorpayKeyId;

  const OrderData({
    required this.id,
    required this.platform,
    required this.planCode,
    required this.days,
    required this.amount,
    required this.discount,
    required this.total,
    required this.status,
    required this.createdAt,
    required this.checkoutUrl,
    required this.upiIntent,
    this.method,
    this.utr,
    this.razorpayOrderId,
    this.razorpayKeyId,
  });

  factory OrderData.fromJson(Map<String, dynamic> j) => OrderData(
        id: Json.s(j['id']),
        platform: Json.s(j['platform']),
        planCode: Json.s(j['plan_code'], Json.s(j['planCode'])),
        days: Json.i(j['days']),
        amount: Json.i(j['amount']),
        discount: Json.i(j['discount']),
        total: Json.i(j['total']),
        status: Json.s(j['status'], 'pending'),
        method: j['method'] is String ? j['method'] as String : null,
        utr: j['utr'] is String ? j['utr'] as String : null,
        createdAt: Json.dt(j['created_at'] ?? j['createdAt']),
        checkoutUrl: Json.s(j['checkoutUrl']),
        upiIntent: Json.s(j['upiIntent']),
        razorpayOrderId: null,
        razorpayKeyId: null,
      );

  OrderData copyWith({String? status, String? utr}) => OrderData(
        id: id,
        platform: platform,
        planCode: planCode,
        days: days,
        amount: amount,
        discount: discount,
        total: total,
        status: status ?? this.status,
        method: method,
        utr: utr ?? this.utr,
        createdAt: createdAt,
        checkoutUrl: checkoutUrl,
        upiIntent: upiIntent,
        razorpayOrderId: razorpayOrderId,
        razorpayKeyId: razorpayKeyId,
      );
}

class CheckoutInfo {
  final String url;
  final String upiIntent;
  final String? razorpayOrderId;
  final String? razorpayKeyId;

  const CheckoutInfo({
    required this.url,
    required this.upiIntent,
    this.razorpayOrderId,
    this.razorpayKeyId,
  });

  factory CheckoutInfo.fromJson(Map<String, dynamic> j) => CheckoutInfo(
        url: Json.s(j['url']),
        upiIntent: Json.s(j['upiIntent']),
        razorpayOrderId: j['razorpayOrderId'] is String ? j['razorpayOrderId'] as String : null,
        razorpayKeyId: j['razorpayKeyId'] is String ? j['razorpayKeyId'] as String : null,
      );
}

class CreatedOrder {
  final OrderData order;
  final CheckoutInfo checkout;
  const CreatedOrder(this.order, this.checkout);

  factory CreatedOrder.fromJson(Map<String, dynamic> j) => CreatedOrder(
        OrderData.fromJson((j['order'] as Map?)?.cast<String, dynamic>() ?? {}),
        CheckoutInfo.fromJson((j['checkout'] as Map?)?.cast<String, dynamic>() ?? {}),
      );
}

class HistoryEntry {
  final String id;
  final String platform;
  final String outcome;
  final double? fare;
  final String? pickup;
  final String? dropoff;
  final DateTime? createdAt;
  final bool local;

  const HistoryEntry({
    required this.id,
    required this.platform,
    required this.outcome,
    this.fare,
    this.pickup,
    this.dropoff,
    this.createdAt,
    this.local = false,
  });

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        id: Json.s(j['id']),
        platform: Json.s(j['platform']),
        outcome: Json.s(j['outcome'], 'accepted'),
        fare: Json.d(j['fare']),
        pickup: j['pickup'] is String ? j['pickup'] as String : null,
        dropoff: j['dropoff'] is String ? j['dropoff'] as String : null,
        createdAt: Json.dt(j['createdAt'] ?? j['created_at']),
      );

  bool get accepted => outcome == 'accepted';
}

class OrderSummary {
  final String id;
  final String platform;
  final String planCode;
  final int days;
  final int amount;
  final int discount;
  final int total;
  final String status;
  final String? utr;
  final DateTime? createdAt;

  const OrderSummary({
    required this.id,
    required this.platform,
    required this.planCode,
    required this.days,
    required this.amount,
    required this.discount,
    required this.total,
    required this.status,
    this.utr,
    this.createdAt,
  });

  factory OrderSummary.fromJson(Map<String, dynamic> j) => OrderSummary(
        id: Json.s(j['id']),
        platform: Json.s(j['platform']),
        planCode: Json.s(j['plan_code']),
        days: Json.i(j['days']),
        amount: Json.i(j['amount']),
        discount: Json.i(j['discount']),
        total: Json.i(j['total']),
        status: Json.s(j['status']),
        utr: j['utr'] is String ? j['utr'] as String : null,
        createdAt: Json.dt(j['created_at']),
      );
}

class ReferralInfo {
  final String name;
  final String phone;
  final String status;
  final num bonus;
  final DateTime? createdAt;

  const ReferralInfo({
    required this.name,
    required this.phone,
    required this.status,
    required this.bonus,
    this.createdAt,
  });

  factory ReferralInfo.fromJson(Map<String, dynamic> j) => ReferralInfo(
        name: Json.s(j['name']),
        phone: Json.s(j['phone']),
        status: Json.s(j['status']),
        bonus: j['bonus'] is num ? j['bonus'] as num : 0,
        createdAt: Json.dt(j['createdAt']),
      );
}

class EarningsData {
  final String referralCode;
  final num referralBonus;
  final num totalEarned;
  final num pending;
  final int referralCount;
  final int joinedCount;
  final List<ReferralInfo> referrals;

  const EarningsData({
    required this.referralCode,
    required this.referralBonus,
    required this.totalEarned,
    required this.pending,
    required this.referralCount,
    required this.joinedCount,
    required this.referrals,
  });

  factory EarningsData.fromJson(Map<String, dynamic> j) => EarningsData(
        referralCode: Json.s(j['referralCode']),
        referralBonus: j['referralBonus'] is num ? j['referralBonus'] as num : 25,
        totalEarned: j['totalEarned'] is num ? j['totalEarned'] as num : 0,
        pending: j['pending'] is num ? j['pending'] as num : 0,
        referralCount: Json.i(j['referralCount']),
        joinedCount: Json.i(j['joinedCount']),
        referrals: ((j['referrals'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => ReferralInfo.fromJson(e.cast<String, dynamic>()))
            .toList(),
      );
}

class SupportMessage {
  final String role;
  final String body;
  final DateTime? createdAt;

  const SupportMessage({required this.role, required this.body, this.createdAt});

  factory SupportMessage.fromJson(Map<String, dynamic> j) => SupportMessage(
        role: Json.s(j['role'], 'bot'),
        body: Json.s(j['body']),
        createdAt: Json.dt(j['created_at']),
      );

  bool get mine => role == 'user';
}
