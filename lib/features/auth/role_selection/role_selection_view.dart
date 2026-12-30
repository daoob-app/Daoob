import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

class RoleSelectionView extends StatelessWidget {
  const RoleSelectionView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundBlue,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),

              // Back button
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.white,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(
                      Icons.arrow_back_ios,
                      color: AppColors.textBrown,
                      size: 18,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              Text('كيف تريد استخدام دؤوب؟', style: AppTextStyles.heading),

              const SizedBox(height: 8),

              Text('اختر دورك للمتابعة', style: AppTextStyles.body),

              const SizedBox(height: 24),

              // Seeker card
              _RoleCard(
                title: 'باحث عن فرص',
                subtitle: 'ابحث عن عمل أو استشارة وقدّم عليها',
                imagePath: 'assets/images/character/bee_role_seeker.png',
                color: const Color(0xFF8CCBFF),
                onTap: () {
                  Navigator.pushNamed(context, '/seeker-registration-step1');
                },
              ),

              const SizedBox(height: 20),

              // Provider card
              _RoleCard(
                title: 'مقدم خدمة',
                subtitle: 'انشر فرصًا أو قدّم استشاراتك',
                imagePath: 'assets/images/character/bee_role_provider.png',
                color: AppColors.honey,
                onTap: () {
                  Navigator.pushNamed(context, '/provider-registration-step1');
                },
              ),

              const SizedBox(height: 24),

              Center(
                child: RichText(
                  text: TextSpan(
                    text: 'لديك حساب بالفعل؟ ',
                    style: AppTextStyles.body,
                    children: [
                      TextSpan(
                        text: 'سجّل دخولك',
                        style: AppTextStyles.link,
                        recognizer: TapGestureRecognizer()
                          ..onTap = () {
                            Navigator.pushNamed(context, '/login');
                          },
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- Reusable role card widget ----

class _RoleCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String imagePath;
  final Color color;
  final VoidCallback onTap;

  const _RoleCard({
    required this.title,
    required this.subtitle,
    required this.imagePath,
    required this.color,
    required this.onTap,
  });

  // A faint honeycomb cell in the corner of the card.
  Widget _cell(double size, double alpha) {
    return Icon(
      Icons.hexagon,
      size: size,
      color: Colors.white.withValues(alpha: alpha),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 224,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Stack(
          children: [
            // Faint honeycomb cells in the corners.
            Positioned(left: -26, top: -30, child: _cell(130, 0.35)),
            Positioned(left: 78, top: -44, child: _cell(90, 0.20)),
            Positioned(left: -14, bottom: -34, child: _cell(120, 0.25)),

            // The bee.
            Positioned(
              left: 6,
              bottom: -14,
              child: Image.asset(imagePath, height: 184, fit: BoxFit.contain),
            ),

            // Arrow (always points left, whatever the text direction).
            const Positioned(
              left: 14,
              top: 14,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Icon(
                  Icons.chevron_left,
                  color: AppColors.textBrown,
                  size: 36,
                ),
              ),
            ),

            // Title and one short line.
            Positioned(
              right: 24,
              top: 44,
              width: 165,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      style: AppTextStyles.heading.copyWith(fontSize: 24),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(subtitle, style: AppTextStyles.body),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
