class AdminStrings {
  AdminStrings._();

  // Access & Common
  static const String adminPanelTitle = 'অ্যাডমিন প্যানেল';
  static const String superAdminBadge = 'সুপার অ্যাডমিন';
  static const String accessDenied = 'প্রবেশাধিকার নেই';
  static const String accessDeniedSubtitle =
      'এই অংশটি শুধুমাত্র অ্যাডমিনদের জন্য সংরক্ষিত।';
  static const String permissionDenied =
      'অনুমতি নেই (Permission Denied)। অনুগ্রহ করে অ্যাডমিন অ্যাকাউন্ট দিয়ে লগইন করুন।';
  static const String genericError = 'কিছু একটা সমস্যা হয়েছে। আবার চেষ্টা করুন।';
  static const String retry = 'আবার চেষ্টা করুন';
  static const String loading = 'লোড হচ্ছে...';
  static const String cancel = 'বাতিল';
  static const String confirm = 'নিশ্চিত করুন';
  static const String refresh = 'রিফ্রেশ';

  // Logout
  static const String logout = 'লগ আউট';
  static const String logoutConfirmTitle = 'অ্যাডমিন লগ আউট?';
  static const String logoutConfirmBody =
      'আপনি কি অ্যাডমিন প্যানেল থেকে লগ আউট করতে চান?';

  // Navigation (6 Admin Tabs)
  static const String navDashboard = 'ড্যাশবোর্ড';
  static const String navUsers = 'ব্যবহারকারী';
  static const String navPayments = 'পেমেন্ট';
  static const String navSupport = 'সাপোর্ট';
  static const String navPromos = 'প্রোমো কোড';
  static const String navNotifications = 'নোটিফিকেশন';

  // Dashboard
  static const String dashboardTitle = 'অ্যাডমিন ড্যাশবোর্ড';
  static const String dashboardSubtitle = 'প্ল্যাটফর্মের সার্বিক অবস্থা ও পরিসংখ্যান';
  static const String totalUsers = 'মোট ব্যবহারকারী';
  static const String freeUsers = 'ফ্রি প্ল্যান';
  static const String monthlyActiveUsers = 'মাসিক (সক্রিয়)';
  static const String yearlyActiveUsers = 'বার্ষিক (সক্রিয়)';
  static const String lifetimeUsers = 'লাইফটাইম';
  static const String blockedUsers = 'ব্লকড ইউজার';
  static const String pendingPayments = 'পেন্ডিং পেমেন্ট';
  static const String openTickets = 'ওপেন টিকিট';
  static const String activePromos = 'সক্রিয় প্রোমো';
  static const String totalRevenue = 'মোট আয়';
  static const String monthlyRevenue = 'এই মাসের আয়';
  static const String totalApprovedPayments = 'অনুমোদিত পেমেন্ট';

  // Users Management
  static const String usersTitle = 'ব্যবহারকারী ব্যবস্থাপনা';
  static const String userSearchHint = 'নাম বা ইমেইল দিয়ে খুঁজুন...';
  static const String noUsersFound = 'কোনো ব্যবহারকারী পাওয়া যায়নি।';
  static const String userNotFound = 'এই ইমেইলে কোনো ব্যবহারকারী পাওয়া যায়নি।';
  static const String planLabel = 'প্ল্যান';
  static const String expiryLabel = 'মেয়াদ';
  static const String noExpiry = 'মেয়াদহীন';
  static const String blockedBadge = 'ব্লকড';
  static const String activeBadge = 'সক্রিয়';
  static const String blockUser = 'ব্লক করুন';
  static const String unblockUser = 'আনব্লক করুন';
  static const String userBlockedSuccess = 'ব্যবহারকারীকে ব্লক করা হয়েছে।';
  static const String userUnblockedSuccess = 'ব্যবহারকারীকে আনব্লক করা হয়েছে।';
  static const String deleteUser = 'ইউজার ডিলিট';
  static const String deleteUserTitle = 'ব্যবহারকারী মুছে ফেলবেন?';
  static const String deleteUserWarning =
      'এই ব্যবহারকারীর প্রোফাইল ও শপ ডেটা মুছে ফেলা হবে। নিশ্চিত করতে নিচে ব্যবহারকারীর ইমেইল লিখুন:';
  static const String deleteEmailHint = 'ব্যবহারকারীর ইমেইল লিখুন';
  static const String deleteEmailMismatch = 'ইমেইল মেলেনি।';
  static const String userDeletedSuccess = 'ব্যবহারকারী সফলভাবে মুছে ফেলা হয়েছে।';

  // Plan names
  static const String planFree = 'ফ্রি';
  static const String planMonthly = 'মাসিক প্রো';
  static const String planYearly = 'বাৎসরিক প্রো';
  static const String planLifetime = 'লাইফটাইম প্রো';
  static const String planAll = 'সব প্ল্যান';

  // Payments
  static const String paymentsTitle = 'পেমেন্ট ব্যবস্থাপনা';
  static const String paymentSearchHint = 'ইমেইল, TrxID বা ফোন নম্বর দিয়ে খুঁজুন...';
  static const String tabPending = 'পেন্ডিং';
  static const String tabApproved = 'অনুমোদিত';
  static const String tabRejected = 'বাতিল';
  static const String noPayments = 'এই তালিকায় কোনো পেমেন্ট নেই।';
  static const String trxIdLabel = 'TrxID';
  static const String senderNumberLabel = 'প্রেরক নম্বর';
  static const String methodLabel = 'মাধ্যম';
  static const String timeLabel = 'সময়';
  static const String rejectReasonLabel = 'বাতিলের কারণ';
  static const String approve = 'অনুমোদন';
  static const String reject = 'বাতিল';
  static const String approveConfirmTitle = 'পেমেন্ট অনুমোদন করবেন?';
  static const String approveConfirmBody =
      'অনুমোদন করলে পেমেন্টটি approved হবে এবং ব্যবহারকারীর প্রো প্ল্যান সক্রিয়/বর্ধিত হবে।';
  static const String approveSuccess = 'পেমেন্ট অনুমোদন ও প্রো প্ল্যান সক্রিয় হয়েছে!';
  static const String rejectConfirmTitle = 'পেমেন্ট বাতিল করবেন?';
  static const String rejectReasonHint = 'বাতিলের কারণ লিখুন (আবশ্যক)';
  static const String rejectReasonRequired = 'বাতিলের কারণ লেখা আবশ্যক।';
  static const String rejectSuccess = 'পেমেন্ট বাতিল করা হয়েছে।';
  static const String alreadyReviewedError =
      'এই পেমেন্টটি ইতিমধ্যেই যাচাই করা হয়েছে।';
  static const String unknownUser = 'অজানা ব্যবহারকারী';

  // Support
  static const String supportTitle = 'সাপোর্ট কমিউনিকেশন';
  static const String filterOpen = 'ওপেন';
  static const String filterAnswered = 'উত্তরিত';
  static const String filterClosed = 'বন্ধ';
  static const String noTickets = 'কোনো সাপোর্ট টিকিট নেই।';
  static const String ticketChatTitle = 'সাপোর্ট চ্যাট';
  static const String noMessages = 'এখনো কোনো বার্তা নেই।';
  static const String replyHint = 'ব্যবহারকারীকে উত্তর লিখুন...';
  static const String send = 'পাঠান';
  static const String closeTicket = 'টিকিট বন্ধ করুন';
  static const String reopenTicket = 'টিকিট পুনরায় খুলুন';
  static const String closeTicketTitle = 'টিকিট বন্ধ করবেন?';
  static const String closeTicketBody =
      'টিকিটটি বন্ধ করলে এর স্ট্যাটাস closed হয়ে যাবে।';
  static const String ticketClosedSuccess = 'টিকিট বন্ধ করা হয়েছে।';
  static const String ticketReopenedSuccess = 'টিকিট পুনরায় খোলা হয়েছে।';
  static const String ticketAlreadyClosed = 'এই টিকিটটি বন্ধ করা হয়েছে।';
  static const String replyTooLong = 'বার্তা ২০০০ অক্ষরের বেশি হতে পারবে না।';
  static const String replyEmpty = 'অনুগ্রহ করে একটি বার্তা লিখুন।';

  // Promo Codes
  static const String promosTitle = 'পেমেন্ট প্রোমো কোড';
  static const String generatePromo = 'নতুন প্রোমো কোড তৈরি';
  static const String noPromos = 'এখনো কোনো পেমেন্ট প্রোমো কোড তৈরি করা হয়নি।';
  static const String promoCreatedSuccess = 'প্রোমো কোড তৈরি হয়েছে!';
  static const String promoDeletedSuccess = 'প্রোমো কোড মুছে ফেলা হয়েছে।';
  static const String promoCopied = 'প্রোমো কোড কপি করা হয়েছে!';

  // Push Notifications Channel
  static const String notificationsTitle = 'পুশ নোটিফিকেশন চ্যানেল';
  static const String sendPushNotification = 'নতুন পুশ পাঠান';
  static const String noNotifications =
      'নোটিফিকেশন চ্যানেলে এখনো কোনো বার্তা পাঠানো হয়নি।';
  static const String pushSentSuccess =
      'নোটিফিকেশন চ্যানেলে পুশ পাঠানো হয়েছে!';
  static const String repushSuccess =
      'নোটিফিকেশন চ্যানেলে আবার পুশ পাঠানো হয়েছে!';
  static const String notificationDeletedSuccess =
      'নোটিফিকেশন মুছে ফেলা হয়েছে।';

  // Auth block message
  static const String accountBlockedMessage =
      'আপনার অ্যাকাউন্টটি ব্লক করা হয়েছে। সহায়তার জন্য অ্যাডমিনের সাথে যোগাযোগ করুন।';
}
