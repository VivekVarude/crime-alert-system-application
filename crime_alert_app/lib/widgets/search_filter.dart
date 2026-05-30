import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class SearchFilterWidget extends StatelessWidget {
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  final TextEditingController? controller;
  final List<Widget>? filterChips;

  const SearchFilterWidget({
    super.key,
    this.hintText = 'Search...',
    required this.onChanged,
    this.onClear,
    this.controller,
    this.filterChips,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
              ),
            ],
          ),
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(color: AppColors.textSecondary),
              prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary),
              suffixIcon: controller?.text.isNotEmpty == true
                  ? IconButton(
                      icon: const Icon(Icons.clear, color: AppColors.textSecondary),
                      onPressed: () {
                        controller?.clear();
                        onClear?.call();
                      },
                    )
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ),
        if (filterChips != null && filterChips!.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: filterChips!
                  .map((chip) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: chip,
                      ))
                  .toList(),
            ),
          ),
      ],
    );
  }
}

enum FilterType { all, high, medium, low }

class FilterChip extends StatelessWidget {
  final String label;
  final FilterType type;
  final FilterType selectedType;
  final ValueChanged<FilterType> onSelected;
  final int? count;

  const FilterChip({
    super.key,
    required this.label,
    required this.type,
    required this.selectedType,
    required this.onSelected,
    this.count,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = type == selectedType;
    final color = _getColor();

    return GestureDetector(
      onTap: () => onSelected(type),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade300,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : AppColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.3)
                      : color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  count.toString(),
                  style: TextStyle(
                    color: isSelected ? Colors.white : color,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Color _getColor() {
    switch (type) {
      case FilterType.high:
        return AppColors.danger;
      case FilterType.medium:
        return AppColors.warning;
      case FilterType.low:
        return AppColors.success;
      case FilterType.all:
        return AppColors.primaryPurple;
    }
  }
}

class SeverityFilterChips extends StatelessWidget {
  final FilterType selectedType;
  final ValueChanged<FilterType> onSelected;
  final int highCount;
  final int mediumCount;
  final int lowCount;
  final int totalCount;

  const SeverityFilterChips({
    super.key,
    required this.selectedType,
    required this.onSelected,
    required this.highCount,
    required this.mediumCount,
    required this.lowCount,
    required this.totalCount,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          FilterChip(
            label: 'All',
            type: FilterType.all,
            selectedType: selectedType,
            onSelected: onSelected,
            count: totalCount,
          ),
          const SizedBox(width: 8),
          FilterChip(
            label: 'High',
            type: FilterType.high,
            selectedType: selectedType,
            onSelected: onSelected,
            count: highCount,
          ),
          const SizedBox(width: 8),
          FilterChip(
            label: 'Medium',
            type: FilterType.medium,
            selectedType: selectedType,
            onSelected: onSelected,
            count: mediumCount,
          ),
          const SizedBox(width: 8),
          FilterChip(
            label: 'Low',
            type: FilterType.low,
            selectedType: selectedType,
            onSelected: onSelected,
            count: lowCount,
          ),
        ],
      ),
    );
  }
}