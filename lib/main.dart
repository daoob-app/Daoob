import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'features/chat/chat_navigation.dart';
import 'features/chat/views/chat_conversation_view.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/landing/landing_view.dart';
import 'features/auth/role_selection/role_selection_view.dart';
import 'features/auth/login/login_view.dart';
import 'features/auth/reset_password/reset_password_view.dart';
import 'features/seeker/registration/seeker_registration_step1_view.dart';
import 'features/provider/registration/provider_registration_step1_view.dart';
import 'features/seeker/navigation/seeker_navigation_view.dart';
import 'features/provider/navigation/provider_navigation_view.dart';
import 'features/admin/navigation/admin_navigation_view.dart';
import 'features/provider/opportunities/provider_create_opportunity_view.dart';
import 'features/provider/opportunities/provider_publish_opportunity_view.dart';
import 'features/provider/models/provider_opportunity_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // The conversation screen (task #19), used by every «المحادثة» button
  // and the «الرسائل» list.
  ChatNavigation.conversationBuilder =
      (context, chat) => ChatConversationView(chat: chat);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Daoob',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      builder: (context, child) {
        return Directionality(textDirection: TextDirection.rtl, child: child!);
      },
      initialRoute: '/',
      routes: {
        '/': (context) => const LandingView(),
        '/role-selection': (context) => const RoleSelectionView(),
        '/login': (context) => const LoginView(),
        '/seeker-registration-step1': (context) =>
            const SeekerRegistrationStep1View(),
        '/provider-registration-step1': (context) =>
            const ProviderRegistrationStep1View(),
        '/reset-password': (context) => const ResetPasswordView(),
        '/seeker-account': (context) => const SeekerNavigationView(),
        '/provider-account': (context) => const ProviderNavigationView(),
        '/provider-create-opportunity': (context) =>
            const ProviderCreateOpportunityView(),

        '/provider-publish-opportunity': (context) {
          final opportunity =
              ModalRoute.of(context)!.settings.arguments
                  as ProviderOpportunityModel;

          return ProviderPublishOpportunityView(opportunity: opportunity);
        },
        '/admin': (context) => const AdminNavigationView(),
      },
    );
  }
}
