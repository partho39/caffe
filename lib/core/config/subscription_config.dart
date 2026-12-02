class SubscriptionPlanInfo {
  final String id;
  final String title;
  final String titleBn;
  final int priceBdt;
  final int? durationDays; // null = lifetime
  final String subtitle;
  final bool isPopular;

  const SubscriptionPlanInfo({
    required this.id,
    required this.title,
    required this.titleBn,
    required this.priceBdt,
    required this.durationDays,
    required this.subtitle,
    this.isPopular = false,
  });
}

class SubscriptionConfig {
  static const String bkashPersonalNumber = '01772352206';
  static const String superAdminEmail = 'sarkerpartho88@gmail.com';

  static const int freeMenuItemLimit = 5;
  static const int freeTableLimit = 3;
  static const int renewalReminderDays = 7;

  static const String newUserPromoCode = 'CAFE100';
  static const int newUserPromoDurationDays = 30;

  static const SubscriptionPlanInfo monthly = SubscriptionPlanInfo(
    id: 'monthly',
    title: 'Monthly Pro',
    titleBn: 'মাসিক প্রো (৩০ দিন)',
    priceBdt: 50,
    durationDays: 30,
    subtitle: '৩০ দিনের জন্য সব প্রিমিয়াম সুবিধা',
  );

  static const SubscriptionPlanInfo yearly = SubscriptionPlanInfo(
    id: 'yearly',
    title: 'Yearly Pro',
    titleBn: 'বাৎসরিক প্রো (৩৬৫ দিন)',
    priceBdt: 350,
    durationDays: 365,
    subtitle: '৩৬৫ দিনের জন্য সাশ্রয়ী প্যাকেজ',
    isPopular: true,
  );

  static const SubscriptionPlanInfo lifetime = SubscriptionPlanInfo(
    id: 'lifetime',
    title: 'Lifetime Pro',
    titleBn: 'লাইফটাইম প্রো',
    priceBdt: 2500,
    durationDays: null,
    subtitle: 'একবার পেমেন্টে আজীবন প্রিমিয়াম',
  );

  static const List<SubscriptionPlanInfo> allPlans = [
    monthly,
    yearly,
    lifetime,
  ];

  static SubscriptionPlanInfo? getPlanById(String planId) {
    for (final plan in allPlans) {
      if (plan.id == planId) return plan;
    }
    return null;
  }

  static bool isSuperAdminEmail(String? email) {
    if (email == null) return false;
    return email.trim().toLowerCase() == superAdminEmail.toLowerCase();
  }
}
