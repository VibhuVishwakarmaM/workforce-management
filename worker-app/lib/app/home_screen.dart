import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:worker_app/app/router/app_routes.dart';
import 'package:worker_app/config/env_config.dart';
import 'package:worker_app/core/constants/app_constants.dart';

/// Minimal initial home screen placeholder for the worker mobile app.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        actions: [
          TextButton.icon(
            onPressed: () => context.go(AppRoutes.login),
            icon: const Icon(Icons.login),
            label: const Text('Sign In'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppConstants.organizationLabel,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Worker mobile application foundation is ready.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Chip(
                    avatar: Icon(
                      EnvConfig.isSupabaseConfigured
                          ? Icons.cloud_done_outlined
                          : Icons.cloud_off_outlined,
                      size: 18,
                    ),
                    label: Text(
                      EnvConfig.isSupabaseConfigured
                          ? 'Supabase config detected'
                          : 'Offline placeholder mode',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Planned Modules',
            style: textTheme.titleSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          const _ModulePlaceholderTile(
            icon: Icons.location_on_outlined,
            title: 'Attendance & GPS Check-In',
            subtitle: 'Assigned office check-in, check-out, and history',
          ),
          const _ModulePlaceholderTile(
            icon: Icons.assignment_outlined,
            title: 'Assigned Tasks',
            subtitle: 'View current project and daily task assignments',
          ),
          const _ModulePlaceholderTile(
            icon: Icons.payments_outlined,
            title: 'Wages & Salary',
            subtitle: 'Daily wage rates, paid amounts, and pending balance',
          ),
          const _ModulePlaceholderTile(
            icon: Icons.person_outline,
            title: 'Worker Profile',
            subtitle: 'Personal details, assigned office, and account settings',
          ),
        ],
      ),
    );
  }
}

class _ModulePlaceholderTile extends StatelessWidget {
  const _ModulePlaceholderTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Text('Soon'),
        ),
      ),
    );
  }
}
