import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/admin_user_model.dart';

/// Arabic labels and colors for the values stored on an account.
/// Shared by the users list and the account details screen so both
/// always show the exact same wording. Wording matches the rest of the
/// app (role selection, ProviderAccountView's badges).
class AdminUserLabels {
  AdminUserLabels._();

  static String role(String role) {
    switch (role) {
      case AdminUserModel.roleSeeker:
        return 'باحث عن فرص';
      case AdminUserModel.roleProvider:
        return 'مقدم خدمة';
      case AdminUserModel.roleAdmin:
        return 'مشرف';
      default:
        return 'غير محدد';
    }
  }

  static String accountStatus(String status) {
    switch (status) {
      case AdminUserModel.statusActive:
        return 'نشط';
      case AdminUserModel.statusSuspended:
        return 'موقوف';
      default:
        return 'غير معروف';
    }
  }

  static Color accountStatusColor(String status) {
    switch (status) {
      case AdminUserModel.statusActive:
        return AppColors.success;
      case AdminUserModel.statusSuspended:
        return AppColors.error;
      default:
        return AppColors.grey;
    }
  }

  static String identityType(String type) {
    switch (type) {
      case 'company':
        return 'شركة';
      case 'expert':
        return 'خبير';
      case 'normalPerson':
        return 'فرد';
      default:
        return 'غير محدد';
    }
  }

  static String verificationStatus(String status) {
    switch (status) {
      case 'approved':
        return 'موثّق';
      case 'rejected':
        return 'مرفوض';
      case 'pending':
        return 'قيد المراجعة';
      default:
        return 'غير معروف';
    }
  }

  static Color verificationStatusColor(String status) {
    switch (status) {
      case 'approved':
        return AppColors.success;
      case 'rejected':
        return AppColors.error;
      case 'pending':
        return AppColors.peach;
      default:
        return AppColors.grey;
    }
  }
}
