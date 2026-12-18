import 'package:flutter/material.dart';

import 'app_colors.dart';

abstract final class AppTextStyles {
  static const TextTheme textTheme = TextTheme(
    displaySmall: TextStyle(
      color: AppColors.ink,
      fontSize: 32,
      fontWeight: FontWeight.w700,
      height: 38 / 32,
    ),
    headlineSmall: TextStyle(
      color: AppColors.ink,
      fontSize: 24,
      fontWeight: FontWeight.w700,
      height: 30 / 24,
    ),
    titleLarge: TextStyle(
      color: AppColors.ink,
      fontSize: 18,
      fontWeight: FontWeight.w700,
      height: 24 / 18,
    ),
    titleMedium: TextStyle(
      color: AppColors.ink,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 24 / 16,
    ),
    bodyLarge: TextStyle(
      color: AppColors.ink,
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 24 / 16,
    ),
    bodyMedium: TextStyle(
      color: AppColors.inkMuted,
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 20 / 14,
    ),
    labelLarge: TextStyle(
      color: AppColors.ink,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 20 / 14,
    ),
    labelMedium: TextStyle(
      color: AppColors.inkMuted,
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 16 / 12,
    ),
    labelSmall: TextStyle(
      color: AppColors.inkMuted,
      fontSize: 11,
      fontWeight: FontWeight.w600,
      height: 16 / 11,
      letterSpacing: 0.8,
    ),
  );
}
