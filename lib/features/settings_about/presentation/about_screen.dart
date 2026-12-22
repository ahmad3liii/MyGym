import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/design_system/components/app_card.dart';
import '../../../core/design_system/components/brand_wordmark.dart';
import '../../../core/design_system/tokens/brand_tokens.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../l10n/app_localizations.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key, this.onDeveloperTap, this.packageInfo});

  final Future<bool> Function(Uri uri)? onDeveloperTap;
  final PackageInfo? packageInfo;

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  late final Future<PackageInfo> _packageInfo = widget.packageInfo == null
      ? PackageInfo.fromPlatform()
      : Future.value(widget.packageInfo);

  static final _developerUri = Uri.parse('https://lnk.bio/ahmad3liii');

  Future<bool> _openDeveloperLink() async {
    if (widget.onDeveloperTap != null) {
      return widget.onDeveloperTap!(_developerUri);
    }
    return launchUrl(_developerUri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.aboutLiftriq)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: FutureBuilder<PackageInfo>(
            future: _packageInfo,
            builder: (context, snapshot) {
              final version = snapshot.data?.version;
              return ListView(
                children: [
                  AppCard(
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Image.asset(
                            BrandTokens.logoIconPath,
                            width: 112,
                            height: 112,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        const BrandWordmark(fontSize: 30),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          l10n.tagline,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          '${l10n.version}: ${version ?? '...'}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    onTap: _openDeveloperLink,
                    child: Row(
                      children: [
                        const Icon(Icons.person_outline),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            l10n.developer,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                        const Icon(Icons.open_in_new),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
