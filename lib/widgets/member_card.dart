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

  IconData get _relationIcon {
    switch (member.relation.toLowerCase()) {
      case 'father':
      case 'husband':
        return Icons.man_rounded;
      case 'mother':
      case 'wife':
        return Icons.woman_rounded;
      case 'son':
        return Icons.boy_rounded;
      case 'daughter':
        return Icons.girl_rounded;
      case 'grandfather':
      case 'grandmother':
        return Icons.elderly_rounded;
      default:
        return Icons.person_rounded;
    }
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
          color: isSelected ? AppColors.teal.withOpacity(0.12) : AppColors.cardDark,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.teal : AppColors.navyLight.withOpacity(0.6),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Selection indicator / Avatar
              Stack(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _avatarColor.withOpacity(0.15),
                      border: Border.all(
                        color: isSelected ? AppColors.teal : _avatarColor.withOpacity(0.4),
                        width: 2,
                      ),
                    ),
                    child: Center(
                      child: isSelected
                          ? const Icon(Icons.check_rounded, color: AppColors.teal, size: 24)
                          : Text(
                              _initials,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: _avatarColor,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.relation.toLowerCase() == 'me' ? 'Me (self)' : member.relation,
                      style: Theme.of(context).textTheme.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.person_outline_rounded, size: 14, color: AppColors.textSubtle),
                        const SizedBox(width: 4),
                        Text(
                          member.name,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                        ),
                        if (member.age != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 4,
                            height: 4,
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
                    const SizedBox(height: 8),
                    // Medicine count chip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: medicineCount > 0
                            ? AppColors.teal.withOpacity(0.12)
                            : AppColors.navyLight.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: medicineCount > 0
                              ? AppColors.teal.withOpacity(0.3)
                              : AppColors.navyLight,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.medication_rounded,
                            size: 12,
                            color: medicineCount > 0 ? AppColors.teal : AppColors.textSubtle,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            medicineCount > 0
                                ? '$medicineCount medicine${medicineCount > 1 ? 's' : ''}'
                                : 'No medicines',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: medicineCount > 0 ? AppColors.teal : AppColors.textSubtle,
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
                    IconButton(
                      icon: const Icon(Icons.edit_rounded, color: AppColors.teal, size: 20),
                      onPressed: onEdit,
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_rounded, color: AppColors.coral, size: 20),
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (_) => AlertDialog(
                            backgroundColor: AppColors.navyMid,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            title: Text('Delete Member', style: Theme.of(context).textTheme.headlineMedium),
                            content: Text('Do you want to delete this member?', style: Theme.of(context).textTheme.bodyLarge),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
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
