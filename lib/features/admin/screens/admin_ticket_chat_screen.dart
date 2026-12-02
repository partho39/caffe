import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../admin_strings.dart';
import '../models/admin_models.dart';
import '../services/admin_service.dart';
import '../widgets/admin_state_views.dart';

class AdminTicketChatScreen extends StatefulWidget {
  const AdminTicketChatScreen({
    super.key,
    required this.adminService,
    required this.ticket,
  });

  final AdminService adminService;
  final CafeTicketModel ticket;

  @override
  State<AdminTicketChatScreen> createState() => _AdminTicketChatScreenState();
}

class _AdminTicketChatScreenState extends State<AdminTicketChatScreen> {
  final TextEditingController _replyController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isSending = false;
  bool _isClosing = false;
  late bool _isClosed;
  int _lastMessageCount = 0;

  @override
  void initState() {
    super.initState();
    _isClosed = widget.ticket.isClosed;
  }

  @override
  void dispose() {
    _replyController.dispose();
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
    final text = _replyController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(AdminStrings.replyEmpty),
          backgroundColor: AppTheme.errorRed,
        ),
      );
      return;
    }
    if (text.length > 2000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(AdminStrings.replyTooLong),
          backgroundColor: AppTheme.errorRed,
        ),
      );
      return;
    }

    setState(() => _isSending = true);
    try {
      await widget.adminService.sendTicketReply(
        ticketId: widget.ticket.id,
        text: text,
      );
      if (!mounted) return;
      _replyController.clear();
      if (_isClosed) {
        setState(() => _isClosed = false);
      }
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AdminService.isPermissionDenied(e)
                ? AdminStrings.permissionDenied
                : '${AdminStrings.genericError} ($e)',
          ),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _closeTicket() async {
    if (_isClosed || _isClosing) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(AdminStrings.closeTicketTitle),
        content: const Text(AdminStrings.closeTicketBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(AdminStrings.cancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(AdminStrings.closeTicket),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isClosing = true);
    try {
      await widget.adminService.closeTicket(widget.ticket.id);
      if (!mounted) return;
      setState(() => _isClosed = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(AdminStrings.ticketClosedSuccess),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AdminService.isPermissionDenied(e)
                ? AdminStrings.permissionDenied
                : '${AdminStrings.genericError} ($e)',
          ),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isClosing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(
        title: Text(
          widget.ticket.subject.isEmpty
              ? AdminStrings.ticketChatTitle
              : widget.ticket.subject,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (!_isClosed)
            TextButton.icon(
              onPressed: _isClosing ? null : _closeTicket,
              icon: const Icon(
                Icons.check_circle_outline_rounded,
                color: Colors.white,
                size: 18,
              ),
              label: const Text(
                AdminStrings.closeTicket,
                style: TextStyle(color: Colors.white),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          if (_isClosed)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
              color: AppTheme.lightBrown.withValues(alpha: 0.15),
              child: const Text(
                AdminStrings.ticketAlreadyClosed,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.primaryBrown,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Expanded(
            child: StreamBuilder<List<CafeTicketMessageModel>>(
              stream: widget.adminService.ticketMessagesStream(widget.ticket.id),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const AdminLoadingView(message: AdminStrings.loading);
                }
                if (snapshot.hasError) {
                  final err = snapshot.error!;
                  return AdminErrorView(
                    isPermissionDenied: AdminService.isPermissionDenied(err),
                    errorMessage: err.toString(),
                    onRetry: () => setState(() {}),
                  );
                }

                final messages = snapshot.data ?? [];
                if (messages.isEmpty) {
                  return const AdminEmptyView(
                    message: AdminStrings.noMessages,
                    icon: Icons.forum_outlined,
                  );
                }

                if (messages.length != _lastMessageCount) {
                  _lastMessageCount = messages.length;
                  _scrollToBottom();
                }

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) =>
                      _buildMessageBubble(messages[index]),
                );
              },
            ),
          ),
          _buildReplyBox(),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(CafeTicketMessageModel msg) {
    final isAdmin = msg.isAdmin;
    return Align(
      alignment: isAdmin ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isAdmin ? AppTheme.primaryBrown : AppTheme.surfaceWhite,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(isAdmin ? 14 : 4),
            bottomRight: Radius.circular(isAdmin ? 4 : 14),
          ),
          border: isAdmin
              ? null
              : Border.all(color: AppTheme.lightBrown.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment:
              isAdmin ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              msg.text,
              style: TextStyle(
                color: isAdmin ? Colors.white : AppTheme.textDark,
                fontSize: 14.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AdminFormatters.formatDateTime(msg.createdAt),
              style: TextStyle(
                fontSize: 11,
                color: isAdmin
                    ? Colors.white.withValues(alpha: 0.75)
                    : AppTheme.lightBrown,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReplyBox() {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        decoration: BoxDecoration(
          color: AppTheme.surfaceWhite,
          border: Border(
            top: BorderSide(color: AppTheme.lightBrown.withValues(alpha: 0.2)),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _replyController,
                maxLength: 2000,
                minLines: 1,
                maxLines: 4,
                enabled: !_isSending,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendReply(),
                decoration: const InputDecoration(
                  hintText: AdminStrings.replyHint,
                  counterText: '',
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: _isSending ? null : _sendReply,
              icon: _isSending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 18),
              label: const Text(AdminStrings.send),
            ),
          ],
        ),
      ),
    );
  }
}
