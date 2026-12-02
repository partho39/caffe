import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';

DateTime? _parseFirestoreDate(dynamic raw) {
  if (raw == null) return null;
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  if (raw is String) return DateTime.tryParse(raw);
  return null;
}

class UserSupportScreen extends StatefulWidget {
  const UserSupportScreen({super.key});

  @override
  State<UserSupportScreen> createState() => _UserSupportScreenState();
}

class _UserSupportScreenState extends State<UserSupportScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  static final DateFormat _dateFormat = DateFormat('dd MMM, hh:mm a');

  Future<void> _createNewTicket() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final subjectController = TextEditingController();
    final messageController = TextEditingController();
    String? errorText;
    bool isSubmitting = false;

    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('নতুন সাপোর্ট টিকিট'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: subjectController,
                  enabled: !isSubmitting,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    labelText: 'বিষয় (Subject)',
                    hintText: 'যেমন: পেমেন্ট বা অ্যাপ সংক্রান্ত সহায়তা',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: messageController,
                  enabled: !isSubmitting,
                  maxLines: 3,
                  maxLength: 2000,
                  decoration: const InputDecoration(
                    labelText: 'বিস্তারিত লিখুন',
                    hintText: 'আপনার সমস্যা বা প্রশ্ন লিখুন...',
                    counterText: '',
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Text(
                      errorText!,
                      style: TextStyle(color: Colors.red.shade800, fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.pop(ctx, false),
              child: const Text('বাতিল'),
            ),
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      final subject = subjectController.text.trim();
                      final message = messageController.text.trim();
                      if (subject.isEmpty || message.isEmpty) {
                        setDialogState(() {
                          errorText = 'বিষয় এবং বিস্তারিত উভয়ই লিখুন।';
                        });
                        return;
                      }

                      setDialogState(() {
                        isSubmitting = true;
                        errorText = null;
                      });

                      try {
                        final ticketRef = _firestore.collection('tickets').doc();
                        final msgRef = ticketRef.collection('messages').doc();
                        final displayName =
                            (user.displayName?.trim().isNotEmpty == true)
                                ? user.displayName!.trim()
                                : (user.email ?? 'Shop Owner');

                        // Write parent ticket first so rules checking parent
                        // doc existence (`get` or `getAfter`) both succeed.
                        await ticketRef.set({
                          'uid': user.uid,
                          'userEmail': user.email ?? '',
                          'userName': displayName,
                          'subject': subject,
                          'status': 'open',
                          'lastMessage': message,
                          'lastMessageAt': FieldValue.serverTimestamp(),
                          'createdAt': FieldValue.serverTimestamp(),
                        });

                        await msgRef.set({
                          'senderId': user.uid,
                          'senderRole': 'user',
                          'text': message,
                          'createdAt': FieldValue.serverTimestamp(),
                        });

                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } on FirebaseException catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            isSubmitting = false;
                            errorText = e.code == 'permission-denied'
                                ? 'অনুমতি পাওয়া যায়নি (permission-denied)। অনুগ্রহ করে আবার চেষ্টা করুন।'
                                : 'পাঠানো যায়নি: ${e.message ?? e.code}';
                          });
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            isSubmitting = false;
                            errorText = 'সমস্যা হয়েছে: $e';
                          });
                        }
                      }
                    },
              child: isSubmitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('পাঠান'),
            ),
          ],
        ),
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 350), () {
      subjectController.dispose();
      messageController.dispose();
    });

    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সাপোর্ট টিকিট পাঠানো হয়েছে! অ্যাডমিন শীঘ্রই উত্তর দেবেন।'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      return const Center(child: Text('অনুগ্রহ করে লগইন করুন।'));
    }

    return Column(
      children: [
        Container(
          color: AppTheme.surfaceWhite,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'অ্যাডমিন সাপোর্ট',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: AppTheme.textDark,
                      ),
                    ),
                    Text(
                      'যেকোনো সমস্যায় সরাসরি অ্যাডমিনের সাথে কথা বলুন',
                      style: TextStyle(fontSize: 12, color: AppTheme.lightBrown),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: _createNewTicket,
                icon: const Icon(Icons.add_comment_rounded, size: 18),
                label: const Text('নতুন মেসেজ'),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _firestore
                .collection('tickets')
                .where('uid', isEqualTo: uid)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline,
                            size: 44, color: AppTheme.errorRed),
                        const SizedBox(height: 10),
                        Text(
                          'টিকিট লোড করা যায়নি: ${snapshot.error}',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => setState(() {}),
                          child: const Text('আবার চেষ্টা করুন'),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final docs = List<QueryDocumentSnapshot<Map<String, dynamic>>>.from(
                snapshot.data?.docs ?? const [],
              );
              docs.sort((a, b) {
                final aData = a.data();
                final bData = b.data();
                final aDate = _parseFirestoreDate(aData['lastMessageAt']) ??
                    _parseFirestoreDate(aData['createdAt']) ??
                    DateTime(2000);
                final bDate = _parseFirestoreDate(bData['lastMessageAt']) ??
                    _parseFirestoreDate(bData['createdAt']) ??
                    DateTime(2000);
                return bDate.compareTo(aDate);
              });

              if (docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.support_agent_rounded,
                        size: 56,
                        color: AppTheme.lightBrown.withValues(alpha: 0.5),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'এখনো কোনো সাপোর্ট টিকিট নেই।',
                        style: TextStyle(color: AppTheme.lightBrown),
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final doc = docs[index];
                  final data = doc.data();
                  final subject = (data['subject'] ?? '').toString();
                  final status =
                      (data['status'] ?? 'open').toString().toLowerCase();
                  final lastMessage = (data['lastMessage'] ?? '').toString();
                  final updatedAt = _parseFirestoreDate(data['lastMessageAt']) ??
                      _parseFirestoreDate(data['createdAt']);

                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: status == 'answered'
                            ? Colors.green.withValues(alpha: 0.14)
                            : AppTheme.primaryBrown.withValues(alpha: 0.12),
                        child: Icon(
                          Icons.support_agent_rounded,
                          color: status == 'answered'
                              ? Colors.green.shade700
                              : AppTheme.primaryBrown,
                        ),
                      ),
                      title: Text(
                        subject.isEmpty ? 'সাপোর্ট টিকিট' : subject,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lastMessage.isEmpty
                                ? 'স্ট্যাটাস: $status'
                                : lastMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (updatedAt != null)
                            Text(
                              _dateFormat.format(updatedAt.toLocal()),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.lightBrown,
                              ),
                            ),
                        ],
                      ),
                      trailing: Chip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: status == 'answered'
                            ? Colors.green.withValues(alpha: 0.12)
                            : (status == 'closed'
                                ? Colors.grey.withValues(alpha: 0.15)
                                : Colors.orange.withValues(alpha: 0.14)),
                        label: Text(
                          status == 'answered'
                              ? 'উত্তরিত'
                              : (status == 'closed' ? 'বন্ধ' : 'অপেক্ষমাণ'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: status == 'answered'
                                ? Colors.green.shade800
                                : (status == 'closed'
                                    ? Colors.grey.shade700
                                    : Colors.orange.shade900),
                          ),
                        ),
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => _UserTicketChatScreen(
                              ticketId: doc.id,
                              subject: subject,
                              initialIsClosed: status == 'closed',
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _UserTicketChatScreen extends StatefulWidget {
  const _UserTicketChatScreen({
    required this.ticketId,
    required this.subject,
    required this.initialIsClosed,
  });

  final String ticketId;
  final String subject;
  final bool initialIsClosed;

  @override
  State<_UserTicketChatScreen> createState() => _UserTicketChatScreenState();
}

class _UserTicketChatScreenState extends State<_UserTicketChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  bool _isSending = false;
  int _lastMessageCount = 0;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendReply() async {
    final text = _controller.text.trim();
    final uid = _auth.currentUser?.uid;
    if (text.isEmpty || uid == null || _isSending) return;
    if (text.length > 2000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('বার্তা সর্বোচ্চ ২০০০ অক্ষরের মধ্যে হতে হবে।'),
          backgroundColor: AppTheme.errorRed,
        ),
      );
      return;
    }

    setState(() => _isSending = true);
    try {
      final ticketRef = _firestore.collection('tickets').doc(widget.ticketId);
      final msgRef = ticketRef.collection('messages').doc();

      await msgRef.set({
        'senderId': uid,
        'senderRole': 'user',
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
      });
      await ticketRef.update({
        'status': 'open',
        'lastMessage': text,
        'lastMessageAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      _controller.clear();
      _scrollToBottom();
    } on FirebaseException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.code == 'permission-denied'
                ? 'মেসেজ পাঠানোর অনুমতি নেই (permission-denied)।'
                : 'মেসেজ পাঠানো যায়নি: ${e.message ?? e.code}',
          ),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('মেসেজ পাঠাতে সমস্যা হয়েছে: $e'),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _reopenTicket() async {
    try {
      await _firestore.collection('tickets').doc(widget.ticketId).update({
        'status': 'open',
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('টিকিট পুনরায় চালু করা যায়নি: $e'),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _firestore.collection('tickets').doc(widget.ticketId).snapshots(),
      builder: (context, ticketSnap) {
        final ticketData = ticketSnap.data?.data();
        final status = (ticketData?['status'] ??
                (widget.initialIsClosed ? 'closed' : 'open'))
            .toString()
            .toLowerCase();
        final isClosed = status == 'closed';

        return Scaffold(
          backgroundColor: AppTheme.backgroundCream,
          appBar: AppBar(
            title: Text(
              widget.subject.isEmpty ? 'সাপোর্ট চ্যাট' : widget.subject,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          body: Column(
            children: [
              if (isClosed)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  color: AppTheme.lightBrown.withValues(alpha: 0.14),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'এই সাপোর্ট টিকিটটি বন্ধ করা হয়েছে।',
                          style: TextStyle(
                            color: AppTheme.primaryBrown,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _reopenTicket,
                        child: const Text('আবার খুলুন'),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _firestore
                      .collection('tickets')
                      .doc(widget.ticketId)
                      .collection('messages')
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.error_outline,
                                  size: 44, color: AppTheme.errorRed),
                              const SizedBox(height: 10),
                              Text(
                                'মেসেজ লোড করা যায়নি: ${snapshot.error}',
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final docs =
                        List<QueryDocumentSnapshot<Map<String, dynamic>>>.from(
                      snapshot.data?.docs ?? const [],
                    );
                    docs.sort((a, b) {
                      final aTime = _parseFirestoreDate(a.data()['createdAt']);
                      final bTime = _parseFirestoreDate(b.data()['createdAt']);
                      if (aTime == null && bTime == null) return 0;
                      if (aTime == null) return 1;
                      if (bTime == null) return -1;
                      return aTime.compareTo(bTime);
                    });

                    if (docs.length != _lastMessageCount) {
                      _lastMessageCount = docs.length;
                      _scrollToBottom();
                    }

                    if (docs.isEmpty) {
                      return const Center(
                        child: Text(
                          'এখনো কোনো মেসেজ নেই।',
                          style: TextStyle(color: AppTheme.lightBrown),
                        ),
                      );
                    }

                    return ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final data = docs[index].data();
                        final role =
                            (data['senderRole'] ?? 'user').toString().toLowerCase();
                        final isAdminMsg =
                            role == 'admin' || role == 'super_admin';
                        final isUser = !isAdminMsg;
                        final sentAt = _parseFirestoreDate(data['createdAt']);

                        return Align(
                          alignment: isUser
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.of(context).size.width * 0.78,
                            ),
                            decoration: BoxDecoration(
                              color: isUser
                                  ? AppTheme.primaryBrown
                                  : AppTheme.surfaceWhite,
                              borderRadius: BorderRadius.circular(14),
                              border: isUser
                                  ? null
                                  : Border.all(
                                      color: AppTheme.lightBrown
                                          .withValues(alpha: 0.25),
                                    ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isUser ? 'আপনি' : 'অ্যাডমিন',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isUser
                                        ? AppTheme.accentGold
                                        : AppTheme.primaryBrown,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  (data['text'] ?? '').toString(),
                                  style: TextStyle(
                                    color: isUser
                                        ? Colors.white
                                        : AppTheme.textDark,
                                    fontSize: 14,
                                  ),
                                ),
                                if (sentAt != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    UserSupportScreenDateFormat.format(sentAt),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: isUser
                                          ? Colors.white70
                                          : AppTheme.lightBrown,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              if (!isClosed)
                SafeArea(
                  top: false,
                  child: Container(
                    color: AppTheme.surfaceWhite,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            enabled: !_isSending,
                            maxLength: 2000,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _sendReply(),
                            decoration: const InputDecoration(
                              hintText: 'বার্তা লিখুন...',
                              isDense: true,
                              counterText: '',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: AppTheme.primaryBrown,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _isSending ? null : _sendReply,
                          icon: _isSending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class UserSupportScreenDateFormat {
  static final DateFormat _fmt = DateFormat('hh:mm a');
  static String format(DateTime dt) => _fmt.format(dt.toLocal());
}
