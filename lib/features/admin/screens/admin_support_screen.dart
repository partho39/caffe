import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../admin_strings.dart';
import '../models/admin_models.dart';
import '../services/admin_service.dart';
import '../widgets/admin_state_views.dart';
import 'admin_ticket_chat_screen.dart';

class AdminSupportScreen extends StatefulWidget {
  const AdminSupportScreen({super.key, required this.adminService});

  final AdminService adminService;

  @override
  State<AdminSupportScreen> createState() => _AdminSupportScreenState();
}

class _AdminSupportScreenState extends State<AdminSupportScreen> {
  static const List<String> _statuses = ['open', 'answered', 'closed'];
  static const List<String> _labels = [
    AdminStrings.filterOpen,
    AdminStrings.filterAnswered,
    AdminStrings.filterClosed,
  ];

  int _selectedFilterIndex = 0;

  String get _currentStatus => _statuses[_selectedFilterIndex];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildFilterBar(),
        Expanded(
          child: StreamBuilder<List<CafeTicketModel>>(
            stream: widget.adminService.ticketsStream(_currentStatus),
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

              final tickets = snapshot.data ?? [];
              if (tickets.isEmpty) {
                return const AdminEmptyView(
                  message: AdminStrings.noTickets,
                  icon: Icons.support_agent_rounded,
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: tickets.length,
                itemBuilder: (context, index) => _buildTicketCard(tickets[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFilterBar() {
    return Container(
      color: AppTheme.surfaceWhite,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: List.generate(_labels.length, (index) {
          final isSelected = index == _selectedFilterIndex;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: index < 2 ? 8 : 0),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _selectedFilterIndex = index),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.primaryBrown
                        : AppTheme.backgroundCream,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.primaryBrown
                          : AppTheme.lightBrown.withValues(alpha: 0.3),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _labels[index],
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Colors.white : AppTheme.textDark,
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildTicketCard(CafeTicketModel ticket) {
    final isOpen = ticket.isOpen;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: isOpen
          ? AppTheme.accentGold.withValues(alpha: 0.14)
          : AppTheme.surfaceWhite,
      elevation: isOpen ? 2 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isOpen
              ? AppTheme.accentGold
              : AppTheme.lightBrown.withValues(alpha: 0.18),
          width: isOpen ? 1.5 : 1,
        ),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: isOpen
              ? AppTheme.errorRed.withValues(alpha: 0.14)
              : AppTheme.primaryBrown.withValues(alpha: 0.12),
          child: Icon(
            isOpen
                ? Icons.mark_chat_unread_rounded
                : Icons.chat_bubble_outline_rounded,
            color: isOpen ? AppTheme.errorRed : AppTheme.primaryBrown,
            size: 20,
          ),
        ),
        title: Text(
          ticket.subject.isEmpty ? ticket.id : ticket.subject,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: isOpen ? FontWeight.bold : FontWeight.w600,
            color: AppTheme.textDark,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (ticket.lastMessage.isNotEmpty)
                Text(
                  ticket.lastMessage,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: AppTheme.textDark),
                ),
              const SizedBox(height: 2),
              Text(
                '${ticket.userEmail.isNotEmpty ? ticket.userEmail : ticket.uid} • ${AdminFormatters.formatDateTime(ticket.lastMessageAt ?? ticket.createdAt)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppTheme.lightBrown),
              ),
            ],
          ),
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: AppTheme.primaryBrown,
        ),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => AdminTicketChatScreen(
                adminService: widget.adminService,
                ticket: ticket,
              ),
            ),
          );
        },
      ),
    );
  }
}
