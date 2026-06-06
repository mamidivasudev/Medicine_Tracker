import 'package:flutter/material.dart';
import '../models/member.dart';
import '../theme/app_theme.dart';

class MemberCard extends StatelessWidget {
  final Member member;
  final int medicineCount;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool isSelected;

  const MemberCard({
    super.key,
    required this.member,
    required this.medicineCount,
    required this.onTap,
    this.onLongPress,
    required this.onEdit,
    required this.onDelete,
    this.isSelected = false,
  });

  Color get _avatarColor {
    final colors = AppColors.avatarColors;
    return colors[(member.id ?? 0) % colors.length];
  }

  String get _initials {
    final parts = member.name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return member.name.isNotEmpty ? member.name[0].toUpperCase() : '?';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primarySurface
              : AppColors.bgSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.borderLight,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Avatar
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected
                      ? AppColors.primary.withOpacity(0.15)
                      : _avatarColor.withOpacity(0.12),
                  border: Border.all(
                    color: isSelected ? AppColors.primary : _avatarColor.withOpacity(0.5),
                    width: 2,
                  ),
                ),
                child: Center(
                  child: isSelected
                      ? const Icon(Icons.check_rounded, color: AppColors.primary, size: 26)
                      : Text(
                          _initials,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: _avatarColor,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 14),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.relation.toLowerCase() == 'me' ? 'Me (self)' : member.relation,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(Icons.person_outline_rounded, size: 13, color: AppColors.textSubtle),
                        const SizedBox(width: 4),
                        Text(
                          member.name,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                        ),
                        if (member.age != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 3,
                            height: 3,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.textSubtle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${member.age} yrs',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Medicine count chip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: medicineCount > 0
                            ? AppColors.primary.withOpacity(0.10)
                            : AppColors.bgSubtle,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: medicineCount > 0
                              ? AppColors.primary.withOpacity(0.25)
                              : AppColors.borderLight,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.medication_rounded,
                            size: 13,
                            color: medicineCount > 0 ? AppColors.primary : AppColors.textSubtle,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            medicineCount > 0
                                ? '$medicineCount medicine${medicineCount > 1 ? 's' : ''}'
                                : 'No medicines',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: medicineCount > 0 ? AppColors.primary : AppColors.textSubtle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (!isSelected)
                Row(
                  children: [
                    _ActionButton(
                      icon: Icons.edit_rounded,
                      color: AppColors.blue,
                      onTap: onEdit,
                    ),
                    const SizedBox(width: 4),
                    _ActionButton(
                      icon: Icons.delete_rounded,
                      color: AppColors.coral,
                      onTap: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('Delete Member'),
                            content: const Text('Do you want to delete this member?'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: const Text('Cancel'),
                              ),
                              ElevatedButton(
                                onPressed: () => Navigator.pop(context, true),
                                style: ElevatedButton.styleFrom(backgroundColor: AppColors.coral),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) onDelete();
                      },
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Icon(icon, size: 18, color: color),
      ),
    );
  }
}
