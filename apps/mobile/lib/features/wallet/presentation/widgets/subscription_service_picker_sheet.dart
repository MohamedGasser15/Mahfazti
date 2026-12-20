import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:my_wallet/core/constants/currency_constants.dart';
import 'package:my_wallet/core/themes/ios_system_colors.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/widgets/app_adaptive_search_field.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/core/widgets/app_icon_picker_modal.dart';
import 'package:my_wallet/features/wallet/data/models/category_group_model.dart';
import 'package:my_wallet/features/wallet/data/models/category_model.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_group_service.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/currency_picker_screen.dart';
import 'package:my_wallet/features/wallet/presentation/utils/category_icon_helper.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

class SubscriptionServicePreset {
  final String id;
  final String name;
  final String? domain;
  final String categoryKey;
  final bool isPopular;
  final IconData fallbackIcon;
  final Color brandColor;

  const SubscriptionServicePreset({
    required this.id,
    required this.name,
    this.domain,
    required this.categoryKey,
    this.isPopular = false,
    required this.fallbackIcon,
    required this.brandColor,
  });

  String? get logoUrl => domain == null
      ? null
      : 'https://www.google.com/s2/favicons?domain=$domain&sz=128';
}

class SubscriptionServiceSelection {
  final SubscriptionServicePreset? preset;
  final bool isCustom;
  final String title;
  final double amount;
  final String currency;
  final String billingCycle;
  final DateTime nextRenewalDate;
  final String categoryName;
  final String? accountId;
  final String whoAdds;
  final String? notes;
  final IconData? icon;

  const SubscriptionServiceSelection({
    this.preset,
    this.isCustom = false,
    required this.title,
    required this.amount,
    required this.currency,
    required this.billingCycle,
    required this.nextRenewalDate,
    required this.categoryName,
    this.accountId,
    this.whoAdds = 'me',
    this.notes,
    this.icon,
  });
}

const List<({String key, String en, String ar})> kSubscriptionServiceCategories = [
  (key: 'streaming', en: 'STREAMING', ar: 'البث والترفيه'),
  (key: 'ai_dev', en: 'AI & DEV', ar: 'الذكاء الاصطناعي والبرمجة'),
  (key: 'cloud_productivity', en: 'CLOUD & PRODUCTIVITY', ar: 'السحابة والإنتاجية'),
  (key: 'communication', en: 'COMMUNICATION', ar: 'التواصل'),
  (key: 'vpn_security', en: 'VPN & SECURITY', ar: 'الحماية و VPN'),
  (key: 'news_media', en: 'NEWS & MEDIA', ar: 'الأخبار والمحتوى'),
  (key: 'education', en: 'EDUCATION', ar: 'التعليم'),
  (key: 'health_fitness', en: 'HEALTH & FITNESS', ar: 'الصحة واللياقة'),
  (key: 'gaming', en: 'GAMING', ar: 'الألعاب'),
  (key: 'other', en: 'OTHER', ar: 'خدمات أخرى'),
];

const List<SubscriptionServicePreset> kSubscriptionServiceCatalog = [
  // STREAMING
  SubscriptionServicePreset(
    id: 'netflix',
    name: 'Netflix',
    domain: 'netflix.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.movie_filter_rounded,
    brandColor: Color(0xFFE50914),
  ),
  SubscriptionServicePreset(
    id: 'spotify',
    name: 'Spotify',
    domain: 'spotify.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.music_note_rounded,
    brandColor: Color(0xFF1DB954),
  ),
  SubscriptionServicePreset(
    id: 'youtube_premium',
    name: 'YouTube Premium',
    domain: 'youtube.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.play_circle_fill_rounded,
    brandColor: Color(0xFFFF0000),
  ),
  SubscriptionServicePreset(
    id: 'disney_plus',
    name: 'Disney+',
    domain: 'disneyplus.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.movie_rounded,
    brandColor: Color(0xFF0E6E78),
  ),
  SubscriptionServicePreset(
    id: 'apple_music',
    name: 'Apple Music',
    domain: 'music.apple.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.music_note_rounded,
    brandColor: Color(0xFFFA243C),
  ),
  SubscriptionServicePreset(
    id: 'apple_tv',
    name: 'Apple TV+',
    domain: 'tv.apple.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.tv_rounded,
    brandColor: Color(0xFF18181B),
  ),
  SubscriptionServicePreset(
    id: 'amazon_prime',
    name: 'Amazon Prime',
    domain: 'primevideo.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.play_arrow_rounded,
    brandColor: Color(0xFF00A8E1),
  ),
  SubscriptionServicePreset(
    id: 'hbo_max',
    name: 'HBO Max',
    domain: 'max.com',
    categoryKey: 'streaming',
    fallbackIcon: Icons.movie_rounded,
    brandColor: Color(0xFF002BE7),
  ),
  SubscriptionServicePreset(
    id: 'crunchyroll',
    name: 'Crunchyroll',
    domain: 'crunchyroll.com',
    categoryKey: 'streaming',
    fallbackIcon: Icons.live_tv_rounded,
    brandColor: Color(0xFFF47521),
  ),
  SubscriptionServicePreset(
    id: 'audible',
    name: 'Audible',
    domain: 'audible.com',
    categoryKey: 'streaming',
    fallbackIcon: Icons.headphones_rounded,
    brandColor: Color(0xFFF7991C),
  ),
  SubscriptionServicePreset(
    id: 'kindle_unlimited',
    name: 'Kindle Unlimited',
    domain: 'amazon.com',
    categoryKey: 'streaming',
    fallbackIcon: Icons.menu_book_rounded,
    brandColor: Color(0xFFFF9900),
  ),
  SubscriptionServicePreset(
    id: 'hulu',
    name: 'Hulu',
    domain: 'hulu.com',
    categoryKey: 'streaming',
    fallbackIcon: Icons.tv_rounded,
    brandColor: Color(0xFF1CE783),
  ),
  SubscriptionServicePreset(
    id: 'paramount_plus',
    name: 'Paramount+',
    domain: 'paramountplus.com',
    categoryKey: 'streaming',
    fallbackIcon: Icons.movie_rounded,
    brandColor: Color(0xFF0064FF),
  ),
  SubscriptionServicePreset(
    id: 'peacock',
    name: 'Peacock',
    domain: 'peacocktv.com',
    categoryKey: 'streaming',
    fallbackIcon: Icons.live_tv_rounded,
    brandColor: Color(0xFF111111),
  ),
  SubscriptionServicePreset(
    id: 'tidal',
    name: 'Tidal',
    domain: 'tidal.com',
    categoryKey: 'streaming',
    fallbackIcon: Icons.graphic_eq_rounded,
    brandColor: Color(0xFF111111),
  ),
  SubscriptionServicePreset(
    id: 'soundcloud',
    name: 'SoundCloud',
    domain: 'soundcloud.com',
    categoryKey: 'streaming',
    fallbackIcon: Icons.audiotrack_rounded,
    brandColor: Color(0xFFFF5500),
  ),
  SubscriptionServicePreset(
    id: 'mubi',
    name: 'Mubi',
    domain: 'mubi.com',
    categoryKey: 'streaming',
    fallbackIcon: Icons.movie_creation_rounded,
    brandColor: Color(0xFF001489),
  ),
  SubscriptionServicePreset(
    id: 'shahid_vip',
    name: 'Shahid VIP',
    domain: 'shahid.mbc.net',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.live_tv_rounded,
    brandColor: Color(0xFF00A859),
  ),
  SubscriptionServicePreset(
    id: 'watch_it',
    name: 'WATCH IT',
    domain: 'watchit.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.play_circle_filled_rounded,
    brandColor: Color(0xFFFACC15),
  ),
  SubscriptionServicePreset(
    id: 'anghami',
    name: 'Anghami',
    domain: 'anghami.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.music_note_rounded,
    brandColor: Color(0xFF8B5CF6),
  ),
  SubscriptionServicePreset(
    id: 'tod',
    name: 'TOD',
    domain: 'tod.tv',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.sports_soccer_rounded,
    brandColor: Color(0xFFF59E0B),
  ),
  SubscriptionServicePreset(
    id: 'osn_plus',
    name: 'OSN+',
    domain: 'osnplus.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.movie_rounded,
    brandColor: Color(0xFFD946EF),
  ),
  SubscriptionServicePreset(
    id: 'starzplay',
    name: 'StarzPlay',
    domain: 'starzplay.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.movie_rounded,
    brandColor: Color(0xFF1E293B),
  ),
  SubscriptionServicePreset(
    id: 'jawwy_tv',
    name: 'Jawwy TV',
    domain: 'jawwy.tv',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.tv_rounded,
    brandColor: Color(0xFFEA580C),
  ),
  SubscriptionServicePreset(
    id: 'viu',
    name: 'Viu',
    domain: 'viu.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.play_arrow_rounded,
    brandColor: Color(0xFFFACC15),
  ),
  SubscriptionServicePreset(
    id: 'weyyak',
    name: 'Weyyak',
    domain: 'weyyak.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.live_tv_rounded,
    brandColor: Color(0xFFEF4444),
  ),
  SubscriptionServicePreset(
    id: 'yango_play',
    name: 'Yango Play',
    domain: 'yango.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.play_circle_filled_rounded,
    brandColor: Color(0xFF9333EA),
  ),
  SubscriptionServicePreset(
    id: 'deezer',
    name: 'Deezer',
    domain: 'deezer.com',
    categoryKey: 'streaming',
    isPopular: true,
    fallbackIcon: Icons.music_note_rounded,
    brandColor: Color(0xFFA238FF),
  ),
  SubscriptionServicePreset(
    id: 'bein_sports',
    name: 'beIN Sports',
    domain: 'beinsports.com',
    categoryKey: 'streaming',
    fallbackIcon: Icons.sports_soccer_rounded,
    brandColor: Color(0xFF5B21B6),
  ),

  // AI & DEV
  SubscriptionServicePreset(
    id: 'chatgpt_plus',
    name: 'ChatGPT Plus',
    domain: 'openai.com',
    categoryKey: 'ai_dev',
    isPopular: true,
    fallbackIcon: Icons.auto_awesome_rounded,
    brandColor: Color(0xFF10A37F),
  ),
  SubscriptionServicePreset(
    id: 'claude_pro',
    name: 'Claude Pro',
    domain: 'claude.ai',
    categoryKey: 'ai_dev',
    isPopular: true,
    fallbackIcon: Icons.auto_awesome_rounded,
    brandColor: Color(0xFFD97757),
  ),
  SubscriptionServicePreset(
    id: 'cursor',
    name: 'Cursor',
    domain: 'cursor.com',
    categoryKey: 'ai_dev',
    isPopular: true,
    fallbackIcon: Icons.code_rounded,
    brandColor: Color(0xFF18181B),
  ),
  SubscriptionServicePreset(
    id: 'github_copilot',
    name: 'GitHub Copilot',
    domain: 'github.com',
    categoryKey: 'ai_dev',
    isPopular: true,
    fallbackIcon: Icons.code_rounded,
    brandColor: Color(0xFF24292F),
  ),
  SubscriptionServicePreset(
    id: 'midjourney',
    name: 'Midjourney',
    domain: 'midjourney.com',
    categoryKey: 'ai_dev',
    isPopular: true,
    fallbackIcon: Icons.palette_rounded,
    brandColor: Color(0xFF0F172A),
  ),
  SubscriptionServicePreset(
    id: 'perplexity_pro',
    name: 'Perplexity Pro',
    domain: 'perplexity.ai',
    categoryKey: 'ai_dev',
    isPopular: true,
    fallbackIcon: Icons.search_rounded,
    brandColor: Color(0xFF111827),
  ),
  SubscriptionServicePreset(
    id: 'google_gemini',
    name: 'Google Gemini',
    domain: 'gemini.google.com',
    categoryKey: 'ai_dev',
    isPopular: true,
    fallbackIcon: Icons.auto_awesome_rounded,
    brandColor: Color(0xFF4285F4),
  ),
  SubscriptionServicePreset(
    id: 'grammarly',
    name: 'Grammarly',
    domain: 'grammarly.com',
    categoryKey: 'ai_dev',
    isPopular: true,
    fallbackIcon: Icons.spellcheck_rounded,
    brandColor: Color(0xFF15C39A),
  ),

  // CLOUD & PRODUCTIVITY
  SubscriptionServicePreset(
    id: 'icloud_plus',
    name: 'iCloud+',
    domain: 'icloud.com',
    categoryKey: 'cloud_productivity',
    isPopular: true,
    fallbackIcon: Icons.cloud_rounded,
    brandColor: Color(0xFF3B82F6),
  ),
  SubscriptionServicePreset(
    id: 'google_one',
    name: 'Google One',
    domain: 'one.google.com',
    categoryKey: 'cloud_productivity',
    isPopular: true,
    fallbackIcon: Icons.cloud_done_rounded,
    brandColor: Color(0xFF4285F4),
  ),
  SubscriptionServicePreset(
    id: 'microsoft_365',
    name: 'Microsoft 365',
    domain: 'microsoft.com',
    categoryKey: 'cloud_productivity',
    fallbackIcon: Icons.apps_rounded,
    brandColor: Color(0xFF0078D4),
  ),
  SubscriptionServicePreset(
    id: 'dropbox',
    name: 'Dropbox',
    domain: 'dropbox.com',
    categoryKey: 'cloud_productivity',
    fallbackIcon: Icons.folder_shared_rounded,
    brandColor: Color(0xFF0061FF),
  ),
  SubscriptionServicePreset(
    id: 'notion',
    name: 'Notion',
    domain: 'notion.so',
    categoryKey: 'cloud_productivity',
    fallbackIcon: Icons.description_rounded,
    brandColor: Color(0xFF18181B),
  ),
  SubscriptionServicePreset(
    id: 'figma',
    name: 'Figma',
    domain: 'figma.com',
    categoryKey: 'cloud_productivity',
    fallbackIcon: Icons.design_services_rounded,
    brandColor: Color(0xFFA259FF),
  ),
  SubscriptionServicePreset(
    id: 'adobe_cc',
    name: 'Adobe Creative Cloud',
    domain: 'adobe.com',
    categoryKey: 'cloud_productivity',
    fallbackIcon: Icons.brush_rounded,
    brandColor: Color(0xFFFF0000),
  ),
  SubscriptionServicePreset(
    id: 'canva_pro',
    name: 'Canva Pro',
    domain: 'canva.com',
    categoryKey: 'cloud_productivity',
    fallbackIcon: Icons.palette_rounded,
    brandColor: Color(0xFF00C4CC),
  ),
  SubscriptionServicePreset(
    id: 'todoist',
    name: 'Todoist',
    domain: 'todoist.com',
    categoryKey: 'cloud_productivity',
    fallbackIcon: Icons.check_circle_rounded,
    brandColor: Color(0xFFE44332),
  ),
  SubscriptionServicePreset(
    id: 'evernote',
    name: 'Evernote',
    domain: 'evernote.com',
    categoryKey: 'cloud_productivity',
    fallbackIcon: Icons.note_alt_rounded,
    brandColor: Color(0xFF00A82D),
  ),
  SubscriptionServicePreset(
    id: 'apple_one',
    name: 'Apple One',
    domain: 'apple.com',
    categoryKey: 'cloud_productivity',
    fallbackIcon: Icons.apps_rounded,
    brandColor: Color(0xFF18181B),
  ),
  SubscriptionServicePreset(
    id: 'godaddy',
    name: 'GoDaddy',
    domain: 'godaddy.com',
    categoryKey: 'cloud_productivity',
    fallbackIcon: Icons.language_rounded,
    brandColor: Color(0xFF1BDBDB),
  ),
  SubscriptionServicePreset(
    id: 'camscanner',
    name: 'CamScanner',
    domain: 'camscanner.com',
    categoryKey: 'cloud_productivity',
    fallbackIcon: Icons.document_scanner_rounded,
    brandColor: Color(0xFF19BC9C),
  ),
  SubscriptionServicePreset(
    id: 'capcut',
    name: 'CapCut',
    domain: 'capcut.com',
    categoryKey: 'cloud_productivity',
    fallbackIcon: Icons.movie_creation_rounded,
    brandColor: Color(0xFF111111),
  ),
  SubscriptionServicePreset(
    id: 'freepik',
    name: 'Freepik',
    domain: 'freepik.com',
    categoryKey: 'cloud_productivity',
    fallbackIcon: Icons.image_rounded,
    brandColor: Color(0xFF111111),
  ),
  SubscriptionServicePreset(
    id: 'notability',
    name: 'Notability',
    domain: 'notability.com',
    categoryKey: 'cloud_productivity',
    fallbackIcon: Icons.edit_note_rounded,
    brandColor: Color(0xFF1E293B),
  ),

  // COMMUNICATION
  SubscriptionServicePreset(
    id: 'slack',
    name: 'Slack',
    domain: 'slack.com',
    categoryKey: 'communication',
    fallbackIcon: Icons.tag_rounded,
    brandColor: Color(0xFF4A154B),
  ),
  SubscriptionServicePreset(
    id: 'zoom',
    name: 'Zoom',
    domain: 'zoom.us',
    categoryKey: 'communication',
    fallbackIcon: Icons.videocam_rounded,
    brandColor: Color(0xFF2D8CFF),
  ),
  SubscriptionServicePreset(
    id: 'discord_nitro',
    name: 'Discord Nitro',
    domain: 'discord.com',
    categoryKey: 'communication',
    fallbackIcon: Icons.headset_mic_rounded,
    brandColor: Color(0xFF5865F2),
  ),
  SubscriptionServicePreset(
    id: 'truecaller',
    name: 'Truecaller',
    domain: 'truecaller.com',
    categoryKey: 'communication',
    fallbackIcon: Icons.phone_rounded,
    brandColor: Color(0xFF0087FF),
  ),
  SubscriptionServicePreset(
    id: 'snapchat_plus',
    name: 'Snapchat+',
    domain: 'snapchat.com',
    categoryKey: 'communication',
    fallbackIcon: Icons.chat_bubble_rounded,
    brandColor: Color(0xFFFFFC00),
  ),
  SubscriptionServicePreset(
    id: 'whatsapp_business',
    name: 'WhatsApp Business',
    domain: 'whatsapp.com',
    categoryKey: 'communication',
    fallbackIcon: Icons.chat_rounded,
    brandColor: Color(0xFF25D366),
  ),
  SubscriptionServicePreset(
    id: 'getcontact',
    name: 'GetContact',
    domain: 'getcontact.com',
    categoryKey: 'communication',
    fallbackIcon: Icons.phone_in_talk_rounded,
    brandColor: Color(0xFF00AEEF),
  ),
  SubscriptionServicePreset(
    id: 'instagram',
    name: 'Instagram',
    domain: 'instagram.com',
    categoryKey: 'communication',
    fallbackIcon: Icons.camera_alt_rounded,
    brandColor: Color(0xFFE1306C),
  ),

  // VPN & SECURITY
  SubscriptionServicePreset(
    id: 'nordvpn',
    name: 'NordVPN',
    domain: 'nordvpn.com',
    categoryKey: 'vpn_security',
    isPopular: true,
    fallbackIcon: Icons.shield_rounded,
    brandColor: Color(0xFF4687FF),
  ),
  SubscriptionServicePreset(
    id: 'expressvpn',
    name: 'ExpressVPN',
    domain: 'expressvpn.com',
    categoryKey: 'vpn_security',
    isPopular: true,
    fallbackIcon: Icons.vpn_lock_rounded,
    brandColor: Color(0xFFDA3940),
  ),
  SubscriptionServicePreset(
    id: 'surfshark',
    name: 'Surfshark',
    domain: 'surfshark.com',
    categoryKey: 'vpn_security',
    fallbackIcon: Icons.security_rounded,
    brandColor: Color(0xFF178A9C),
  ),
  SubscriptionServicePreset(
    id: '1password',
    name: '1Password',
    domain: '1password.com',
    categoryKey: 'vpn_security',
    fallbackIcon: Icons.lock_rounded,
    brandColor: Color(0xFF0572EC),
  ),

  // NEWS & MEDIA
  SubscriptionServicePreset(
    id: 'nytimes',
    name: 'The New York Times',
    domain: 'nytimes.com',
    categoryKey: 'news_media',
    fallbackIcon: Icons.newspaper_rounded,
    brandColor: Color(0xFF111111),
  ),
  SubscriptionServicePreset(
    id: 'medium',
    name: 'Medium',
    domain: 'medium.com',
    categoryKey: 'news_media',
    fallbackIcon: Icons.article_rounded,
    brandColor: Color(0xFF111111),
  ),
  SubscriptionServicePreset(
    id: 'substack',
    name: 'Substack',
    domain: 'substack.com',
    categoryKey: 'news_media',
    fallbackIcon: Icons.mark_email_read_rounded,
    brandColor: Color(0xFFFF6719),
  ),
  SubscriptionServicePreset(
    id: 'economist',
    name: 'The Economist',
    domain: 'economist.com',
    categoryKey: 'news_media',
    fallbackIcon: Icons.newspaper_rounded,
    brandColor: Color(0xFFE3120B),
  ),

  // EDUCATION
  SubscriptionServicePreset(
    id: 'duolingo_plus',
    name: 'Duolingo Plus',
    domain: 'duolingo.com',
    categoryKey: 'education',
    fallbackIcon: Icons.translate_rounded,
    brandColor: Color(0xFF58CC02),
  ),
  SubscriptionServicePreset(
    id: 'coursera_plus',
    name: 'Coursera Plus',
    domain: 'coursera.org',
    categoryKey: 'education',
    fallbackIcon: Icons.school_rounded,
    brandColor: Color(0xFF0056D2),
  ),
  SubscriptionServicePreset(
    id: 'skillshare',
    name: 'Skillshare',
    domain: 'skillshare.com',
    categoryKey: 'education',
    fallbackIcon: Icons.lightbulb_rounded,
    brandColor: Color(0xFF00FF84),
  ),
  SubscriptionServicePreset(
    id: 'masterclass',
    name: 'MasterClass',
    domain: 'masterclass.com',
    categoryKey: 'education',
    fallbackIcon: Icons.menu_book_rounded,
    brandColor: Color(0xFF111111),
  ),
  SubscriptionServicePreset(
    id: 'udemy',
    name: 'Udemy',
    domain: 'udemy.com',
    categoryKey: 'education',
    fallbackIcon: Icons.school_rounded,
    brandColor: Color(0xFFA435F0),
  ),

  // HEALTH & FITNESS
  SubscriptionServicePreset(
    id: 'headspace',
    name: 'Headspace',
    domain: 'headspace.com',
    categoryKey: 'health_fitness',
    fallbackIcon: Icons.self_improvement_rounded,
    brandColor: Color(0xFFF47D31),
  ),
  SubscriptionServicePreset(
    id: 'calm',
    name: 'Calm',
    domain: 'calm.com',
    categoryKey: 'health_fitness',
    fallbackIcon: Icons.spa_rounded,
    brandColor: Color(0xFF4C8DF6),
  ),
  SubscriptionServicePreset(
    id: 'strava',
    name: 'Strava',
    domain: 'strava.com',
    categoryKey: 'health_fitness',
    fallbackIcon: Icons.directions_run_rounded,
    brandColor: Color(0xFFFC4C02),
  ),
  SubscriptionServicePreset(
    id: 'peloton',
    name: 'Peloton',
    domain: 'onepeloton.com',
    categoryKey: 'health_fitness',
    fallbackIcon: Icons.directions_bike_rounded,
    brandColor: Color(0xFF111111),
  ),
  SubscriptionServicePreset(
    id: 'myfitnesspal',
    name: 'MyFitnessPal',
    domain: 'myfitnesspal.com',
    categoryKey: 'health_fitness',
    fallbackIcon: Icons.fitness_center_rounded,
    brandColor: Color(0xFF0066EE),
  ),
  SubscriptionServicePreset(
    id: 'gym_fitness',
    name: 'Gym / Fitness',
    domain: null,
    categoryKey: 'health_fitness',
    fallbackIcon: Icons.fitness_center_rounded,
    brandColor: Color(0xFFEF4444),
  ),

  // GAMING
  SubscriptionServicePreset(
    id: 'playstation_plus',
    name: 'PlayStation Plus',
    domain: 'playstation.com',
    categoryKey: 'gaming',
    fallbackIcon: Icons.sports_esports_rounded,
    brandColor: Color(0xFF003791),
  ),
  SubscriptionServicePreset(
    id: 'xbox_game_pass',
    name: 'Xbox Game Pass',
    domain: 'xbox.com',
    categoryKey: 'gaming',
    fallbackIcon: Icons.sports_esports_rounded,
    brandColor: Color(0xFF107C10),
  ),
  SubscriptionServicePreset(
    id: 'nintendo_online',
    name: 'Nintendo Online',
    domain: 'nintendo.com',
    categoryKey: 'gaming',
    fallbackIcon: Icons.videogame_asset_rounded,
    brandColor: Color(0xFFE60012),
  ),

  // OTHER (Including local telecom & Egyptian services)
  SubscriptionServicePreset(
    id: 'linkedin_premium',
    name: 'LinkedIn Premium',
    domain: 'linkedin.com',
    categoryKey: 'other',
    fallbackIcon: Icons.work_rounded,
    brandColor: Color(0xFF0A66C2),
  ),
  SubscriptionServicePreset(
    id: 'x_premium',
    name: 'X Premium',
    domain: 'x.com',
    categoryKey: 'other',
    fallbackIcon: Icons.alternate_email_rounded,
    brandColor: Color(0xFF111111),
  ),
  SubscriptionServicePreset(
    id: 'apple_developer',
    name: 'Apple Developer',
    domain: 'developer.apple.com',
    categoryKey: 'other',
    fallbackIcon: Icons.code_rounded,
    brandColor: Color(0xFF18181B),
  ),
  SubscriptionServicePreset(
    id: 'tinder',
    name: 'Tinder',
    domain: 'tinder.com',
    categoryKey: 'other',
    fallbackIcon: Icons.local_fire_department_rounded,
    brandColor: Color(0xFFFF4458),
  ),
  SubscriptionServicePreset(
    id: 'bumble',
    name: 'Bumble',
    domain: 'bumble.com',
    categoryKey: 'other',
    fallbackIcon: Icons.chat_bubble_rounded,
    brandColor: Color(0xFFFFC629),
  ),
  SubscriptionServicePreset(
    id: 'uber_one',
    name: 'Uber One',
    domain: 'uber.com',
    categoryKey: 'other',
    fallbackIcon: Icons.directions_car_rounded,
    brandColor: Color(0xFF111111),
  ),
  SubscriptionServicePreset(
    id: 'costco',
    name: 'Costco',
    domain: 'costco.com',
    categoryKey: 'other',
    fallbackIcon: Icons.storefront_rounded,
    brandColor: Color(0xFFE31837),
  ),
  SubscriptionServicePreset(
    id: 'talabat_pro',
    name: 'Talabat Pro',
    domain: 'talabat.com',
    categoryKey: 'other',
    fallbackIcon: Icons.fastfood_rounded,
    brandColor: Color(0xFFFF5A00),
  ),
  SubscriptionServicePreset(
    id: 'vodafone',
    name: 'Vodafone',
    domain: 'vodafone.com.eg',
    categoryKey: 'other',
    fallbackIcon: Icons.wifi_rounded,
    brandColor: Color(0xFFE60000),
  ),
  SubscriptionServicePreset(
    id: 'orange',
    name: 'Orange',
    domain: 'orange.eg',
    categoryKey: 'other',
    fallbackIcon: Icons.wifi_rounded,
    brandColor: Color(0xFFFF7900),
  ),
  SubscriptionServicePreset(
    id: 'e_and',
    name: 'e& (Etisalat)',
    domain: 'etisalat.eg',
    categoryKey: 'other',
    fallbackIcon: Icons.wifi_rounded,
    brandColor: Color(0xFFE00800),
  ),
  SubscriptionServicePreset(
    id: 'we',
    name: 'WE',
    domain: 'te.eg',
    categoryKey: 'other',
    fallbackIcon: Icons.wifi_rounded,
    brandColor: Color(0xFF702283),
  ),
  SubscriptionServicePreset(
    id: 'telda',
    name: 'Telda',
    domain: 'telda.app',
    categoryKey: 'other',
    fallbackIcon: Icons.credit_card_rounded,
    brandColor: Color(0xFF111111),
  ),
  SubscriptionServicePreset(
    id: 'fawry',
    name: 'Fawry',
    domain: 'fawry.com',
    categoryKey: 'other',
    fallbackIcon: Icons.receipt_long_rounded,
    brandColor: Color(0xFFFACC15),
  ),
  SubscriptionServicePreset(
    id: 'thndr',
    name: 'Thndr',
    domain: 'thndr.app',
    categoryKey: 'other',
    fallbackIcon: Icons.trending_up_rounded,
    brandColor: Color(0xFFFDE047),
  ),
  SubscriptionServicePreset(
    id: 'radarbot',
    name: 'Radarbot',
    domain: 'radarbot.com',
    categoryKey: 'other',
    fallbackIcon: Icons.speed_rounded,
    brandColor: Color(0xFF18181B),
  ),
];

class SubscriptionServiceLogo extends StatelessWidget {
  final SubscriptionServicePreset preset;
  final bool isDark;
  final double size;

  const SubscriptionServiceLogo({
    super.key,
    required this.preset,
    required this.isDark,
    this.size = 58,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF27272A) : Colors.white;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE4E4E7);
    final url = preset.logoUrl;

    Widget fallback() => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: preset.brandColor.withValues(alpha: isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(
        preset.fallbackIcon,
        size: size * 0.46,
        color: preset.brandColor,
      ),
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 0.9),
      ),
      clipBehavior: Clip.antiAlias,
      child: url == null
          ? fallback()
          : Center(
              child: Image.network(
                url,
                width: size * 0.68,
                height: size * 0.68,
                fit: BoxFit.contain,
                cacheWidth: 128,
                errorBuilder: (_, _, _) => fallback(),
              ),
            ),
    );
  }
}

class SubscriptionServicePickerSheet {
  static Future<SubscriptionServiceSelection?> show(
    BuildContext context, {
    required bool isDarkMode,
    String initialCurrency = 'EGP',
    List<AccountItem> accounts = const [],
  }) async {
    final outerSafeBottom = MediaQuery.viewPaddingOf(context).bottom;
    final parentDirection = Directionality.of(context);
    if (Platform.isIOS) {
      return GlassModalSheet.show<SubscriptionServiceSelection>(
        context: context,
        useRootNavigator: true,
        platformViewBackdrop: false,
        halfSize: 0.72,
        fullSize: 0.92,
        initialState: GlassSheetState.full,
        topBorderRadius: 38,
        fullTopBorderRadius: 38,
        bottomMargin: 0,
        bottomBorderRadius: 0,
        fullBottomBorderRadius: 0,
        showDragIndicator: true,
        dragIndicatorColor: isDarkMode
            ? Colors.white.withValues(alpha: 0.35)
            : const Color(0x33000000),
        barrierColor: isDarkMode
            ? const Color(0x80000000)
            : const Color(0x33000000),
        interactionScale: 1.0,
        stretch: 0,
        enableInteractionGlow: false,
        enableSaturationGlow: false,
        fillThreshold: 1.0,
        expandedColor: resolveIosSystemColor(
          context,
          CupertinoColors.systemGroupedBackground,
        ),
        expandedDarkColor: resolveIosSystemColor(
          context,
          CupertinoColors.systemGroupedBackground,
        ),
        quality: GlassQuality.minimal,
        settings: LiquidGlassSettings(
          thickness: 0,
          blur: 0,
          glassColor: resolveIosSystemColor(
            context,
            CupertinoColors.systemGroupedBackground,
          ),
          chromaticAberration: 0,
          lightIntensity: 0,
          ambientStrength: 0,
          fresnelStrength: 0,
          refractiveIndex: 1,
          saturation: 1,
          glowIntensity: 0,
          shadowElevation: 0,
          whitenStrength: 0,
          bodyMode: GlassBodyMode.clear,
        ),
        builder: (sheetCtx) => Directionality(
          textDirection: parentDirection,
          child: Material(
            type: MaterialType.transparency,
            child: DefaultTextStyle(
              style: Theme.of(sheetCtx)
                  .textTheme
                  .bodyMedium!
                  .copyWith(decoration: TextDecoration.none),
              child: _ServicePickerContent(
                isDarkMode: isDarkMode,
                initialCurrency: initialCurrency,
                accounts: accounts,
                safeBottom: outerSafeBottom,
              ),
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<SubscriptionServiceSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Directionality(
        textDirection: parentDirection,
        child: _ServicePickerContent(
          isDarkMode: isDarkMode,
          initialCurrency: initialCurrency,
          accounts: accounts,
        ),
      ),
    );
  }
}

class _ServicePickerContent extends StatefulWidget {
  final bool isDarkMode;
  final String initialCurrency;
  final List<AccountItem> accounts;
  final double safeBottom;

  const _ServicePickerContent({
    required this.isDarkMode,
    this.initialCurrency = 'EGP',
    this.accounts = const [],
    this.safeBottom = 0,
  });

  @override
  State<_ServicePickerContent> createState() => _ServicePickerContentState();
}

class _ServicePickerContentState extends State<_ServicePickerContent> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _localScrollController = ScrollController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  String _query = '';
  bool _browseAll = false;

  // Step 1 = service picker, Step 2 = subscription details form
  int _step = 0;
  SubscriptionServicePreset? _selectedPreset;
  bool _isCustomService = false;
  IconData _customIcon = Icons.repeat_rounded;
  late String _currency;
  String _billingCycle = 'monthly';
  DateTime _nextRenewal = DateTime.now();
  String _categoryEn = 'Entertainment';
  String _categoryAr = 'ترفيه';
  IconData? _selectedCategoryIcon;
  List<Category> _realCategories = const [];
  List<CategoryGroup> _categoryGroups = const [];
  Map<int, String> _categoryGroupMap = const {};
  bool _isLoadingCategories = false;
  final ValueNotifier<int> _categoriesVersion = ValueNotifier<int>(0);
  String? _selectedAccountId;
  String _whoAdds = 'me';

  @override
  void initState() {
    super.initState();
    _currency = widget.initialCurrency;
    final spendable = widget.accounts
        .where((a) => !a.isAll && a.isSpendableAccount)
        .toList();
    if (spendable.isNotEmpty) {
      final main = spendable.firstWhere(
        (a) => a.isMain,
        orElse: () => spendable.first,
      );
      _selectedAccountId = main.id;
    }
    final cached = CategoryRepository.cachedCategories;
    if (cached != null && cached.isNotEmpty) {
      _realCategories = cached;
    }
  }

  Future<void> _loadCategories() async {
    if (_isLoadingCategories) return;
    _isLoadingCategories = true;
    try {
      final catsFuture = CategoryRepository().getAllCategories();
      final groupsFuture = CategoryGroupService.getGroups().catchError(
        (_) => <CategoryGroup>[],
      );
      final mapFuture = CategoryGroupService.getCategoryGroupMappings()
          .catchError((_) => <int, String>{});

      final cats = await catsFuture;
      if (!mounted) return;
      _realCategories = cats;
      _categoriesVersion.value++;

      final results = await Future.wait<dynamic>([groupsFuture, mapFuture]);
      if (!mounted) return;
      _categoryGroups = results[0] as List<CategoryGroup>;
      _categoryGroupMap = results[1] as Map<int, String>;
      _categoriesVersion.value++;
    } catch (_) {
    } finally {
      _isLoadingCategories = false;
    }
  }

  @override
  void dispose() {
    _categoriesVersion.dispose();
    _searchController.dispose();
    _localScrollController.dispose();
    _nameController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _openFormForService({
    SubscriptionServicePreset? preset,
    bool isCustom = false,
  }) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedPreset = preset;
      _isCustomService = isCustom;
      _nameController.text = preset?.name ?? '';
      _step = 1;
    });
    final ctrl =
        ScrollControllerProvider.of(context)?.controller ?? _localScrollController;
    if (ctrl.hasClients) {
      ctrl.jumpTo(0);
    }
  }

  Future<void> _pickRenewalDate(
    BuildContext anchorContext,
    bool isDark,
    bool isAr,
  ) async {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final minD = DateTime(now.year - 1, 1, 1);
    final maxD = DateTime(now.year + 5, 12, 31);
    var safeInitialDate = DateUtils.dateOnly(_nextRenewal);
    if (safeInitialDate.isAfter(maxD)) safeInitialDate = maxD;
    if (safeInitialDate.isBefore(minD)) safeInitialDate = minD;

    if (Platform.isIOS) {
      final selectionColor = isDark ? Colors.white : const Color(0xFF09090B);
      final renderBox = anchorContext.findRenderObject() as RenderBox?;
      final picked = await showCupertinoCalendarPicker(
        anchorContext,
        widgetRenderBox: renderBox,
        initialDate: safeInitialDate,
        minimumDate: minD,
        maximumDate: maxD,
        currentDate: today,
        mainColor: selectionColor,
        barrierColor: Colors.transparent,
        dismissBehaviour: CalendarDismissBehavior.onOusideTapOrDateSelect,
        containerDecoration: CalendarContainerDecoration(
          backgroundColor: isDark ? const Color(0xFF242428) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          backgroundType: CalendarBackgroundType.plainColor,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
              blurRadius: 24,
              spreadRadius: 2,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        headerDecoration: CalendarHeaderDecoration(
          mainColor: selectionColor,
          monthDateStyle: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white : Colors.black,
            letterSpacing: -0.4,
          ),
          monthDateArrowColor: isDark ? Colors.white : Colors.black,
          forwardButtonColor: isDark ? Colors.white : Colors.black,
          backwardButtonColor: isDark ? Colors.white : Colors.black,
        ),
        weekdayDecoration: CalendarWeekdayDecoration(
          textStyle: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.grey[400] : Colors.grey[500],
          ),
        ),
        monthPickerDecoration: CalendarMonthPickerDecoration(
          defaultDayStyle: CalendarMonthPickerDefaultDayStyle(
            textStyle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          selectedDayStyle: CalendarMonthPickerSelectedDayStyle(
            backgroundCircleColor: selectionColor,
            textStyle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.black : Colors.white,
            ),
          ),
          currentDayStyle: CalendarMonthPickerCurrentDayStyle(
            textStyle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: selectionColor,
            ),
          ),
          selectedCurrentDayStyle: CalendarMonthPickerSelectedCurrentDayStyle(
            backgroundCircleColor: selectionColor,
            textStyle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.black : Colors.white,
            ),
          ),
          disabledDayStyle: CalendarMonthPickerDisabledDayStyle(
            textStyle: TextStyle(
              fontSize: 18,
              color: isDark ? Colors.grey[700] : Colors.grey[300],
            ),
          ),
        ),
      );
      if (picked != null && mounted) {
        setState(() => _nextRenewal = picked);
      }
      return;
    }

    final picked = await showDatePicker(
      context: anchorContext,
      initialDate: safeInitialDate,
      firstDate: minD,
      lastDate: maxD,
    );
    if (picked != null && mounted) {
      setState(() => _nextRenewal = picked);
    }
  }

  Future<({String en, String ar, IconData icon})?>
  _showGroupedCategoryPickerSheet({
    required bool isDark,
    required List<(String en, String ar, IconData icon)> fallbackCategories,
  }) async {
    if (_realCategories.isEmpty || _categoryGroups.isEmpty) {
      _loadCategories();
    }
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isRtl = Directionality.of(context) == ui.TextDirection.rtl || isAr;
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final outerSafeBottom = MediaQuery.viewPaddingOf(context).bottom;
    final highContrast = MediaQuery.highContrastOf(context);
    Color resolveSheetColor(
      CupertinoDynamicColor color, {
      required Color fallback,
    }) {
      if (!isIOS) return fallback;
      return isDark
          ? (highContrast
                ? color.darkHighContrastElevatedColor
                : color.darkElevatedColor)
          : (highContrast ? color.highContrastElevatedColor : color.elevatedColor);
    }

    final sheetBg = resolveSheetColor(
      CupertinoColors.systemGroupedBackground,
      fallback: isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8),
    );
    final cardBg = resolveSheetColor(
      CupertinoColors.secondarySystemGroupedBackground,
      fallback: isDark ? const Color(0xFF1C1C1E) : Colors.white,
    );
    final iconBg = resolveSheetColor(
      CupertinoColors.tertiarySystemGroupedBackground,
      fallback: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
    );
    final borderColor = resolveSheetColor(
      CupertinoColors.separator,
      fallback: isDark
          ? Colors.white.withValues(alpha: 0.10)
          : const Color(0xFFE5E7EB),
    );
    final labelColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.label)
        : (isDark ? Colors.white : const Color(0xFF09090B));
    final mutedColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondaryLabel)
        : (isDark ? Colors.grey[400]! : const Color(0xFF71717A));

    final searchCtrl = TextEditingController();
    final searchFocus = FocusNode();
    String searchQuery = '';

    Widget buildCategoryCard(
      BuildContext sheetCtx,
      List<({String en, String ar, IconData icon, int? id})> items,
    ) {
      if (items.isEmpty) return const SizedBox.shrink();
      return Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(20),
          border: (!isIOS || highContrast)
              ? Border.all(color: borderColor)
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (int i = 0; i < items.length; i++) ...[
              if (i > 0)
                Divider(
                  height: isIOS ? 0.5 : 1,
                  thickness: isIOS ? 0.5 : null,
                  indent: isRtl ? 0 : 60,
                  endIndent: isRtl ? 60 : 0,
                  color: isIOS
                      ? borderColor
                      : borderColor.withValues(alpha: 0.7),
                ),
              Builder(
                builder: (_) {
                  final item = items[i];
                  final label = isAr ? item.ar : item.en;
                  final isSelected =
                      item.en.toLowerCase() == _categoryEn.toLowerCase() ||
                      item.ar == _categoryAr;
                  return InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(sheetCtx).pop((
                        en: item.en,
                        ar: item.ar,
                        icon: item.icon,
                      ));
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: iconBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              item.icon,
                              size: 18,
                              color: labelColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: labelColor,
                              ),
                            ),
                          ),
                          if (isSelected)
                            Icon(
                              isIOS
                                  ? CupertinoIcons.check_mark_circled_solid
                                  : Icons.check_circle_rounded,
                              size: 20,
                              color: labelColor,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      );
    }

    Widget buildSheetBody(
      BuildContext sheetCtx,
      ScrollControllerProvider? scrollProvider,
    ) {
      final bottomPad = isIOS ? outerSafeBottom : 0.0;
      return ValueListenableBuilder<int>(
        valueListenable: _categoriesVersion,
        builder: (sheetCtx, _, _) => StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            final q = searchQuery.trim().toLowerCase();
            final hasReal = _realCategories.isNotEmpty;
            final groups = <({String title, List<({String en, String ar, IconData icon, int? id})> items})>[];
            final ungrouped = <({String en, String ar, IconData icon, int? id})>[];

            if (hasReal) {
              final validGroupIds = _categoryGroups.map((g) => g.id).toSet();
              for (final g in _categoryGroups) {
                final groupMatches =
                    q.isNotEmpty &&
                    (g.localizedName(isAr).toLowerCase().contains(q) ||
                        g.name.toLowerCase().contains(q));
                final cats = _realCategories.where((c) {
                  if (_categoryGroupMap[c.id] != g.id) return false;
                  if (q.isEmpty || groupMatches) return true;
                  return c.nameAr.toLowerCase().contains(q) ||
                      c.nameEn.toLowerCase().contains(q);
                }).map((c) {
                  final meta = CategoryIconHelper.getMeta(
                    c.id,
                    isAr ? c.nameAr : c.nameEn,
                  );
                  return (
                    en: c.nameEn,
                    ar: c.nameAr,
                    icon: meta.icon,
                    id: c.id,
                  );
                }).toList();
                if (cats.isNotEmpty) {
                  groups.add((title: g.localizedName(isAr), items: cats));
                }
              }

              for (final c in _realCategories) {
                final gid = _categoryGroupMap[c.id];
                final matches =
                    q.isEmpty ||
                    c.nameAr.toLowerCase().contains(q) ||
                    c.nameEn.toLowerCase().contains(q);
                if ((gid == null || !validGroupIds.contains(gid)) && matches) {
                  final meta = CategoryIconHelper.getMeta(
                    c.id,
                    isAr ? c.nameAr : c.nameEn,
                  );
                  ungrouped.add((
                    en: c.nameEn,
                    ar: c.nameAr,
                    icon: meta.icon,
                    id: c.id,
                  ));
                }
              }
            } else {
              for (final c in fallbackCategories) {
                if (q.isEmpty ||
                    c.$1.toLowerCase().contains(q) ||
                    c.$2.toLowerCase().contains(q)) {
                  ungrouped.add((en: c.$1, ar: c.$2, icon: c.$3, id: null));
                }
              }
            }

            final hasResults = groups.isNotEmpty || ungrouped.isNotEmpty;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(20, isIOS ? 18 : 16, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.l10n.category4,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: labelColor,
                              ),
                            ),
                          ),
                          if (isIOS) const SizedBox(width: 48),
                        ],
                      ),
                      const SizedBox(height: 12),
                      AppAdaptiveSearchField(
                        controller: searchCtrl,
                        focusNode: searchFocus,
                        placeholder: context.l10n.searchCategories,
                        onChanged: (val) =>
                            setSheetState(() => searchQuery = val),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: scrollProvider?.controller,
                    physics:
                        scrollProvider?.physics ?? const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(20, 4, 20, 28 + bottomPad),
                    children: [
                      if (!hasResults)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: Text(
                              context.l10n.noCategoriesFound,
                              style: TextStyle(fontSize: 14, color: mutedColor),
                            ),
                          ),
                        )
                      else ...[
                        for (final grp in groups) ...[
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: 6,
                              bottom: 8,
                              top: 6,
                            ),
                            child: Text(
                              grp.title.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: isAr ? 0 : 0.6,
                                color: mutedColor,
                              ),
                            ),
                          ),
                          buildCategoryCard(sheetCtx, grp.items),
                          const SizedBox(height: 14),
                        ],
                        if (ungrouped.isNotEmpty) ...[
                          if (groups.isNotEmpty)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 6,
                                bottom: 8,
                                top: 6,
                              ),
                              child: Text(
                                context.l10n.others.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: isAr ? 0 : 0.6,
                                  color: mutedColor,
                                ),
                              ),
                            ),
                          buildCategoryCard(sheetCtx, ungrouped),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      );
    }

    final parentDirection = Directionality.of(context);
    try {
      if (Platform.isIOS) {
        return await GlassModalSheet.show<({String en, String ar, IconData icon})>(
          context: context,
          useRootNavigator: true,
          platformViewBackdrop: false,
          halfSize: 0.72,
          fullSize: 0.90,
          initialState: GlassSheetState.half,
          topBorderRadius: 38,
          fullTopBorderRadius: 38,
          bottomMargin: 0,
          bottomBorderRadius: 0,
          fullBottomBorderRadius: 0,
          showDragIndicator: true,
          dragIndicatorColor: isDark
              ? Colors.white.withValues(alpha: 0.35)
              : const Color(0x33000000),
          barrierColor:
              isDark ? const Color(0x80000000) : const Color(0x33000000),
          interactionScale: 1.0,
          stretch: 0,
          enableInteractionGlow: false,
          enableSaturationGlow: false,
          fillThreshold: 1.0,
          expandedColor: sheetBg,
          expandedDarkColor: sheetBg,
          quality: GlassQuality.minimal,
          settings: LiquidGlassSettings(
            thickness: 0,
            blur: 0,
            glassColor: sheetBg,
            chromaticAberration: 0,
            lightIntensity: 0,
            ambientStrength: 0,
            fresnelStrength: 0,
            refractiveIndex: 1,
            saturation: 1,
            glowIntensity: 0,
            shadowElevation: 0,
            whitenStrength: 0,
            bodyMode: GlassBodyMode.clear,
          ),
          builder: (sheetCtx) => CupertinoUserInterfaceLevel(
            data: CupertinoUserInterfaceLevelData.elevated,
            child: Directionality(
              textDirection: parentDirection,
              child: Material(
                type: MaterialType.transparency,
                child: MediaQuery.removePadding(
                  context: sheetCtx,
                  removeBottom: true,
                  child: Container(
                    color: sheetBg,
                    child: Stack(
                      children: [
                        buildSheetBody(
                          sheetCtx,
                          ScrollControllerProvider.of(sheetCtx),
                        ),
                        PositionedDirectional(
                          top: 12,
                          end: 16,
                          child: GlassButton(
                            width: 40,
                            height: 40,
                            shape: const LiquidOval(),
                            useOwnLayer: true,
                            quality: GlassQuality.premium,
                            settings: isDark
                                ? LiquidGlassSettings.ios27Dark
                                : LiquidGlassSettings.ios27Light,
                            onTap: () => Navigator.of(sheetCtx).pop(),
                            icon: Icon(
                              CupertinoIcons.xmark,
                              size: 18,
                              color: labelColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      return await showModalBottomSheet<({String en, String ar, IconData icon})>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: sheetBg,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (sheetCtx) => Directionality(
          textDirection: parentDirection,
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetCtx).height * 0.72,
            child: buildSheetBody(sheetCtx, null),
          ),
        ),
      );
    } finally {
      searchCtrl.dispose();
      searchFocus.dispose();
    }
  }

  Future<T?> _showOptionPickerSheet<T>({
    required String title,
    required List<({T value, String label, String? subtitle, IconData icon})>
    options,
    required T selectedValue,
    required bool isDark,
  }) async {
    final isRtl =
        Directionality.of(context) == ui.TextDirection.rtl ||
        Localizations.localeOf(context).languageCode == 'ar';
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final outerSafeBottom = MediaQuery.viewPaddingOf(context).bottom;
    final highContrast = MediaQuery.highContrastOf(context);
    final iosColorContext = context;
    Color resolveSheetColor(
      CupertinoDynamicColor color, {
      required Color fallback,
    }) {
      if (!isIOS) return fallback;
      final elevated = isDark
          ? (highContrast
                ? color.darkHighContrastElevatedColor
                : color.darkElevatedColor)
          : (highContrast ? color.highContrastElevatedColor : color.elevatedColor);
      return elevated;
    }

    final sheetBg = resolveSheetColor(
      CupertinoColors.systemGroupedBackground,
      fallback: isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8),
    );
    final cardBg = resolveSheetColor(
      CupertinoColors.secondarySystemGroupedBackground,
      fallback: isDark ? const Color(0xFF1C1C1E) : Colors.white,
    );
    final iconBg = resolveSheetColor(
      CupertinoColors.tertiarySystemGroupedBackground,
      fallback: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
    );
    final borderColor = resolveSheetColor(
      CupertinoColors.separator,
      fallback: isDark
          ? Colors.white.withValues(alpha: 0.10)
          : const Color(0xFFE5E7EB),
    );
    final labelColor = isIOS
        ? resolveIosSystemColor(iosColorContext, CupertinoColors.label)
        : (isDark ? Colors.white : const Color(0xFF09090B));
    final mutedColor = isIOS
        ? resolveIosSystemColor(iosColorContext, CupertinoColors.secondaryLabel)
        : (isDark ? Colors.grey[400]! : const Color(0xFF71717A));

    Widget buildSheetBody(
      BuildContext sheetCtx,
      ScrollControllerProvider? scrollProvider,
    ) {
      final bottomPad = isIOS ? outerSafeBottom : 0.0;
      return SingleChildScrollView(
        controller: scrollProvider?.controller,
        physics: scrollProvider?.physics ?? const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          20,
          isIOS ? 18 : 16,
          20,
          28 + bottomPad,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: labelColor,
                    ),
                  ),
                ),
                if (isIOS) const SizedBox(width: 48),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
                border: (!isIOS || highContrast)
                    ? Border.all(color: borderColor)
                    : null,
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (int i = 0; i < options.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: isIOS ? 0.5 : 1,
                        thickness: isIOS ? 0.5 : null,
                        indent: isRtl ? 0 : 60,
                        endIndent: isRtl ? 60 : 0,
                        color: isIOS
                            ? borderColor
                            : borderColor.withValues(alpha: 0.7),
                      ),
                    InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(sheetCtx).pop(options[i].value);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: iconBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                options[i].icon,
                                size: 18,
                                color: labelColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    options[i].label,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: labelColor,
                                    ),
                                  ),
                                  if (options[i].subtitle != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      options[i].subtitle!,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: mutedColor,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (options[i].value == selectedValue)
                              Icon(
                                isIOS
                                    ? CupertinoIcons.check_mark_circled_solid
                                    : Icons.check_circle_rounded,
                                size: 20,
                                color: labelColor,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    final parentDirection = Directionality.of(context);
    if (Platform.isIOS) {
      final hasSubtitle = options.any((o) => o.subtitle != null);
      final estimatedHeight =
          120.0 + options.length * (hasSubtitle ? 70.0 : 60.0) + outerSafeBottom;
      final screenHeight = MediaQuery.sizeOf(context).height;
      final targetHalfSize = (estimatedHeight / screenHeight).clamp(0.32, 0.72);
      return GlassModalSheet.show<T>(
        context: context,
        useRootNavigator: true,
        platformViewBackdrop: false,
        halfSize: targetHalfSize,
        fullSize: 0.85,
        initialState: GlassSheetState.half,
        topBorderRadius: 38,
        fullTopBorderRadius: 38,
        bottomMargin: 0,
        bottomBorderRadius: 0,
        fullBottomBorderRadius: 0,
        showDragIndicator: true,
        dragIndicatorColor: isDark
            ? Colors.white.withValues(alpha: 0.35)
            : const Color(0x33000000),
        barrierColor:
            isDark ? const Color(0x80000000) : const Color(0x33000000),
        interactionScale: 1.0,
        stretch: 0,
        enableInteractionGlow: false,
        enableSaturationGlow: false,
        fillThreshold: 1.0,
        expandedColor: sheetBg,
        expandedDarkColor: sheetBg,
        quality: GlassQuality.minimal,
        settings: LiquidGlassSettings(
          thickness: 0,
          blur: 0,
          glassColor: sheetBg,
          chromaticAberration: 0,
          lightIntensity: 0,
          ambientStrength: 0,
          fresnelStrength: 0,
          refractiveIndex: 1,
          saturation: 1,
          glowIntensity: 0,
          shadowElevation: 0,
          whitenStrength: 0,
          bodyMode: GlassBodyMode.clear,
        ),
        builder: (sheetCtx) => CupertinoUserInterfaceLevel(
          data: CupertinoUserInterfaceLevelData.elevated,
          child: Directionality(
            textDirection: parentDirection,
            child: Material(
              type: MaterialType.transparency,
              child: MediaQuery.removePadding(
                context: sheetCtx,
                removeBottom: true,
                child: Container(
                  color: sheetBg,
                  child: Stack(
                    children: [
                      buildSheetBody(
                        sheetCtx,
                        ScrollControllerProvider.of(sheetCtx),
                      ),
                      PositionedDirectional(
                        top: 12,
                        end: 16,
                        child: GlassButton(
                          width: 40,
                          height: 40,
                          shape: const LiquidOval(),
                          useOwnLayer: true,
                          quality: GlassQuality.premium,
                          settings: isDark
                              ? LiquidGlassSettings.ios27Dark
                              : LiquidGlassSettings.ios27Light,
                          onTap: () => Navigator.of(sheetCtx).pop(),
                          icon: Icon(
                            CupertinoIcons.xmark,
                            size: 18,
                            color: labelColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) => Directionality(
        textDirection: parentDirection,
        child: SafeArea(
          top: false,
          child: buildSheetBody(sheetCtx, null),
        ),
      ),
    );
  }

  Widget _buildGrid(List<SubscriptionServicePreset> items, bool isDark) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 14,
        crossAxisSpacing: 10,
        childAspectRatio: 0.78,
      ),
      itemBuilder: (context, index) {
        final preset = items[index];
        return GestureDetector(
          key: ValueKey('sub_service_${preset.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _openFormForService(preset: preset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SubscriptionServiceLogo(preset: preset, isDark: isDark),
              const SizedBox(height: 6),
              Text(
                preset.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white70 : const Color(0xFF3F3F46),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDarkMode;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isRtl = Directionality.of(context) == ui.TextDirection.rtl || isAr;
    final scrollProvider = ScrollControllerProvider.of(context);
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final sheetBg = isIOS
        ? resolveIosSystemColor(
            context,
            CupertinoColors.systemGroupedBackground,
          )
        : (isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8));
    final cardBg = isIOS
        ? resolveIosSystemColor(
            context,
            CupertinoColors.secondarySystemGroupedBackground,
          )
        : (isDark ? const Color(0xFF1C1C1E) : Colors.white);
    final borderColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.separator)
        : (isDark
              ? Colors.white.withValues(alpha: 0.10)
              : const Color(0xFFE5E7EB));
    final mutedColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondaryLabel)
        : (isDark ? Colors.grey[400]! : const Color(0xFF71717A));

    final trimmed = _query.trim().toLowerCase();
    final isSearching = trimmed.isNotEmpty;
    final filtered = isSearching
        ? kSubscriptionServiceCatalog
              .where((s) => s.name.toLowerCase().contains(trimmed))
              .toList()
        : const <SubscriptionServicePreset>[];
    final popular = kSubscriptionServiceCatalog
        .where((s) => s.isPopular)
        .toList();

    final headerAndSearch = Padding(
      padding: EdgeInsets.fromLTRB(20, isIOS ? 16 : 14, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (!isIOS)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        Icons.close_rounded,
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                    ),
                  ),
                Text(
                  context.l10n.addASubscription,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF222228) : const Color(0xFFF4F4F5),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? const Color(0xFF2E2E36) : const Color(0xFFE4E4E7),
              ),
            ),
            child: TextField(
              controller: _searchController,
              cursorColor: isDark ? Colors.white : const Color(0xFF09090B),
              onChanged: (v) => setState(() => _query = v),
              style: TextStyle(
                fontSize: 14.5,
                color: isDark ? Colors.white : Colors.black,
              ),
              decoration: InputDecoration(
                hintText: context.l10n.searchServices,
                hintStyle: TextStyle(color: mutedColor, fontSize: 14.5),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: mutedColor,
                  size: 20,
                ),
                suffixIcon: isSearching
                    ? IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: mutedColor,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final listContent = Column(
      children: [
        headerAndSearch,
        Expanded(
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            controller: scrollProvider?.controller ?? _localScrollController,
            physics: scrollProvider?.physics ?? const BouncingScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  4,
                  20,
                  28 + (isIOS ? MediaQuery.paddingOf(context).bottom : 0),
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    if (!isSearching) ...[
                // Custom Subscription card
                InkWell(
                  key: const ValueKey('sub_custom_service_btn'),
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _openFormForService(isCustom: true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: (!isIOS || MediaQuery.highContrastOf(context))
                          ? Border.all(color: borderColor)
                          : null,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: (isDark ? Colors.white : Colors.black)
                                .withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.edit_note_rounded,
                            color: isDark ? Colors.white70 : Colors.black87,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l10n.customSubscription,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.white : Colors.black,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                context.l10n.addAnyServiceManually,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: mutedColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          appForwardIcon(isIOS: isIOS, isRtl: isRtl),
                          color: mutedColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 20),

              if (isSearching) ...[
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: Text(
                        context.l10n.noMatchingServicesFound,
                        style: TextStyle(fontSize: 13.5, color: mutedColor),
                      ),
                    ),
                  )
                else
                  _buildGrid(filtered, isDark),
              ] else if (!_browseAll) ...[
                Text(
                  context.l10n.popular3,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: mutedColor,
                  ),
                ),
                const SizedBox(height: 12),
                _buildGrid(popular, isDark),
                const SizedBox(height: 18),
                InkWell(
                  key: const ValueKey('sub_browse_all_btn'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _browseAll = true);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      final ctrl =
                          scrollProvider?.controller ?? _localScrollController;
                      if (ctrl.hasClients) {
                        ctrl.jumpTo(0);
                      }
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: (!isIOS || MediaQuery.highContrastOf(context))
                          ? Border.all(color: borderColor)
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          context.l10n.browseAllServices,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white70 : const Color(0xFF3F3F46),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: isDark ? Colors.white70 : const Color(0xFF3F3F46),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else ...[
                for (final cat in kSubscriptionServiceCategories) ...[
                  Builder(
                    builder: (context) {
                      final catItems = kSubscriptionServiceCatalog
                          .where((s) => s.categoryKey == cat.key)
                          .toList();
                      if (catItems.isEmpty) return const SizedBox.shrink();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr ? cat.ar : cat.en,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: mutedColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildGrid(catItems, isDark),
                          const SizedBox(height: 22),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ]),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final activeBody = _step == 1
        ? _buildFormStep(
            context: context,
            isDark: isDark,
            isAr: isAr,
            isRtl: isRtl,
            isIOS: isIOS,
            scrollProvider: scrollProvider,
            cardBg: cardBg,
            borderColor: borderColor,
            mutedColor: mutedColor,
          )
        : listContent;

    final dismissableBody = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: activeBody,
    );

    if (isIOS) {
      return MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: Container(
          color: sheetBg,
          child: Stack(
            children: [
              dismissableBody,
              PositionedDirectional(
                top: 12,
                start: 14,
                child: GlassButton(
                  width: 44,
                  height: 44,
                  shape: const LiquidOval(),
                  useOwnLayer: true,
                  quality: GlassQuality.premium,
                  settings: isDark
                      ? LiquidGlassSettings.ios27Dark
                      : LiquidGlassSettings.ios27Light,
                  onTap: () {
                    if (_step == 1) {
                      setState(() => _step = 0);
                    } else {
                      Navigator.of(context).pop();
                    }
                  },
                  icon: Icon(
                    _step == 1
                        ? appBackIcon(isIOS: true, isRtl: isRtl)
                        : CupertinoIcons.xmark,
                    size: 20,
                    color: isDark ? Colors.white : const Color(0xFF09090B),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.90,
          child: dismissableBody,
        ),
      ),
    );
  }

  Widget _buildFormStep({
    required BuildContext context,
    required bool isDark,
    required bool isAr,
    required bool isRtl,
    required bool isIOS,
    required ScrollControllerProvider? scrollProvider,
    required Color cardBg,
    required Color borderColor,
    required Color mutedColor,
  }) {
    final spendableAccounts = widget.accounts
        .where((a) => !a.isAll && a.isSpendableAccount)
        .toList();
    AccountItem? selectedAccount;
    for (final acc in spendableAccounts) {
      if (acc.id == _selectedAccountId) {
        selectedAccount = acc;
        break;
      }
    }
    selectedAccount ??=
        spendableAccounts.isNotEmpty ? spendableAccounts.first : null;

    final parsedAmount = MoneyFormatter.parse(_amountController.text) ?? 0.0;
    final trimmedName = _nameController.text.trim();
    final canSubmit = trimmedName.isNotEmpty && parsedAmount > 0;
    final primaryBg = isDark ? Colors.white : const Color(0xFF09090B);
    final primaryFg = isDark ? const Color(0xFF09090B) : Colors.white;
    final dateFmt = DateFormat('d MMM yyyy', isAr ? 'ar' : 'en_US');
    final flag =
        kAllCurrencies
            .where((c) => c.code == _currency)
            .firstOrNull
            ?.flag ??
        '💱';

    final cycles = <(String id, String en, String ar)>[
      ('weekly', 'Weekly', 'أسبوعي'),
      ('monthly', 'Monthly', 'شهري'),
      ('quarterly', 'Quarterly', 'ربع سنوي'),
      ('yearly', 'Yearly', 'سنوي'),
    ];

    final categories = <(String en, String ar, IconData icon)>[
      ('Entertainment', 'ترفيه', Icons.movie_rounded),
      ('Subscriptions', 'اشتراكات', Icons.repeat_rounded),
      ('Utilities & Bills', 'فواتير وخدمات', Icons.receipt_long_rounded),
      ('Software & AI', 'برامج وذكاء اصطناعي', Icons.auto_awesome_rounded),
      ('Health & Fitness', 'صحة ولياقة', Icons.fitness_center_rounded),
      ('Education', 'تعليم', Icons.school_rounded),
    ];

    final fieldBg = isDark ? const Color(0xFF222228) : const Color(0xFFF4F4F5);
    final fieldBorder = isDark
        ? const Color(0xFF2E2E36)
        : const Color(0xFFE4E4E7);
    final cursorColor = isDark ? Colors.white : const Color(0xFF09090B);
    final subtleFill = (isDark ? Colors.white : Colors.black)
        .withValues(alpha: isDark ? 0.08 : 0.05);

    Widget buildSegmented({
      required List<(String id, String label)> items,
      required String selectedId,
      required ValueChanged<String> onSelected,
    }) {
      final selectedIdx = items
          .indexWhere((e) => e.$1 == selectedId)
          .clamp(0, items.length - 1);
      if (isIOS) {
        return GlassSegmentedControl(
          selectedIndex: selectedIdx,
          onSegmentSelected: (idx) {
            HapticFeedback.selectionClick();
            onSelected(items[idx].$1);
          },
          segments: items.map((e) => GlassSegment(label: e.$2)).toList(),
          height: 36,
          useOwnLayer: true,
          backgroundColor: isDark
              ? const Color(0xFF1E1E24)
              : Colors.black.withValues(alpha: 0.06),
          indicatorColor: isDark ? const Color(0xFF2C2C34) : Colors.white,
          selectedTextStyle: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white : Colors.black,
            fontFamily: isAr ? 'Cairo' : null,
          ),
          unselectedTextStyle: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: isDark
                ? Colors.white.withValues(alpha: 0.6)
                : Colors.black.withValues(alpha: 0.55),
            fontFamily: isAr ? 'Cairo' : null,
          ),
        );
      }

      return SizedBox(
        width: double.infinity,
        child: CupertinoSlidingSegmentedControl<String>(
          groupValue: selectedId,
          backgroundColor: fieldBg,
          thumbColor: isDark ? const Color(0xFF2C2C34) : Colors.white,
          onValueChanged: (val) {
            if (val != null) {
              HapticFeedback.selectionClick();
              onSelected(val);
            }
          },
          children: {
            for (final item in items)
              item.$1: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Text(
                  item.$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: item.$1 == selectedId
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: item.$1 == selectedId
                        ? (isDark ? Colors.white : Colors.black)
                        : mutedColor,
                  ),
                ),
              ),
          },
        ),
      );
    }

    Widget sectionCaption(String text) => Padding(
      padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: isAr ? 0 : 0.6,
          color: mutedColor,
        ),
      ),
    );

    Widget groupedRow({
      required IconData icon,
      required String label,
      required Widget trailing,
      required VoidCallback onTap,
    }) {
      return InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: subtleFill,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  icon,
                  size: 17,
                  color: isDark ? Colors.white70 : const Color(0xFF18181B),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : const Color(0xFF09090B),
                  ),
                ),
              ),
              trailing,
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        if (!isIOS)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: IconButton(
                key: const ValueKey('sub_form_back_btn'),
                onPressed: () => setState(() => _step = 0),
                icon: Icon(
                  appBackIcon(isIOS: false, isRtl: isRtl),
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
            ),
          ),

        Expanded(
          child: Builder(
            builder: (ctx) {
              final keyboardInset = MediaQuery.viewInsetsOf(ctx).bottom;
              final viewPadBottom = MediaQuery.viewPaddingOf(ctx).bottom;
              final safeBottom = isIOS
                  ? (widget.safeBottom > viewPadBottom
                        ? widget.safeBottom
                        : viewPadBottom)
                  : 0.0;
              final bottomArea = keyboardInset > 0 ? keyboardInset : safeBottom;
              return Stack(
                children: [
                  SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    controller:
                        scrollProvider?.controller ?? _localScrollController,
                    physics:
                        scrollProvider?.physics ??
                        const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      20,
                      isIOS ? 22 : 4,
                      20,
                      96 + bottomArea,
                    ),
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Centered Hero Service Header
                Center(
                  child: Column(
                    children: [
                      if (_selectedPreset != null) ...[
                        SubscriptionServiceLogo(
                          preset: _selectedPreset!,
                          isDark: isDark,
                          size: 56,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _selectedPreset!.name,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF09090B),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.l10n.recurringSubscription,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: mutedColor,
                          ),
                        ),
                      ] else ...[
                        Text(
                          trimmedName.isNotEmpty
                              ? trimmedName
                              : (context.l10n.customSubscription),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF09090B),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.l10n.recurringSubscription,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: mutedColor,
                          ),
                        ),
                        const SizedBox(height: 14),
                        GestureDetector(
                          key: const ValueKey('sub_custom_icon_btn'),
                          onTap: () async {
                            HapticFeedback.selectionClick();
                            final picked = await showAppIconPicker(
                              context,
                              selectedIcon: _customIcon,
                              isDarkMode: isDark,
                              isAr: isAr,
                            );
                            if (picked != null && mounted) {
                              setState(() => _customIcon = picked);
                            }
                          },
                          child: Column(
                            children: [
                              Container(
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                  color: subtleFill,
                                  borderRadius: BorderRadius.circular(16),
                                  border:
                                      (!isIOS ||
                                          MediaQuery.highContrastOf(context))
                                      ? Border.all(color: borderColor)
                                      : null,
                                ),
                                child: Icon(
                                  _customIcon,
                                  size: 28,
                                  color: isDark ? Colors.white : Colors.black,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: subtleFill,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  context.l10n.tapToChangeIcon,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: mutedColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                if (_isCustomService) ...[
                  sectionCaption(context.l10n.serviceName),
                  Container(
                    padding: isIOS
                        ? const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          )
                        : EdgeInsets.zero,
                    decoration: BoxDecoration(
                      color: fieldBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: fieldBorder),
                    ),
                    child: isIOS
                        ? CupertinoTextField(
                            key: const ValueKey('sub_form_name_field'),
                            controller: _nameController,
                            cursorColor: cursorColor,
                            onChanged: (_) => setState(() {}),
                            padding: EdgeInsets.zero,
                            decoration: const BoxDecoration(),
                            placeholder: context.l10n.eGGymInternetNetflix,
                            placeholderStyle: TextStyle(
                              color: mutedColor,
                              fontSize: 14.5,
                            ),
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                          )
                        : TextField(
                            key: const ValueKey('sub_form_name_field'),
                            controller: _nameController,
                            cursorColor: cursorColor,
                            onChanged: (_) => setState(() {}),
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                            decoration: InputDecoration(
                              hintText: context.l10n.eGGymInternetNetflix,
                              hintStyle: TextStyle(
                                color: mutedColor,
                                fontSize: 14.5,
                              ),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Amount Hero Card
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(20),
                    border: (!isIOS || MediaQuery.highContrastOf(context))
                        ? Border.all(color: borderColor)
                        : null,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.amount,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: isAr ? 0 : 0.6,
                          color: mutedColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              final picked = await CurrencyPickerScreen.open(
                                context,
                                initialCurrency: _currency,
                              );
                              if (picked != null && mounted) {
                                setState(() => _currency = picked);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: subtleFill,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    flag,
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _currency,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? Colors.white
                                          : const Color(0xFF09090B),
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 17,
                                    color: mutedColor,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: isIOS
                                ? CupertinoTextField(
                                    key: const ValueKey(
                                      'sub_form_amount_field',
                                    ),
                                    controller: _amountController,
                                    cursorColor: cursorColor,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    inputFormatters: const [
                                      MoneyInputFormatter(),
                                    ],
                                    onChanged: (_) => setState(() {}),
                                    textAlign: isRtl
                                        ? TextAlign.left
                                        : TextAlign.right,
                                    textDirection: ui.TextDirection.ltr,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    decoration: const BoxDecoration(),
                                    placeholder: '0',
                                    placeholderStyle: TextStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.w900,
                                      color: mutedColor.withValues(alpha: 0.35),
                                    ),
                                    style: TextStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.w900,
                                      color: isDark
                                          ? Colors.white
                                          : const Color(0xFF09090B),
                                    ),
                                  )
                                : TextField(
                                    key: const ValueKey(
                                      'sub_form_amount_field',
                                    ),
                                    controller: _amountController,
                                    cursorColor: cursorColor,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    inputFormatters: const [
                                      MoneyInputFormatter(),
                                    ],
                                    onChanged: (_) => setState(() {}),
                                    textAlign: isRtl
                                        ? TextAlign.left
                                        : TextAlign.right,
                                    textDirection: ui.TextDirection.ltr,
                                    style: TextStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.w900,
                                      color: isDark
                                          ? Colors.white
                                          : const Color(0xFF09090B),
                                    ),
                                    decoration: InputDecoration(
                                      hintText: '0',
                                      hintStyle: TextStyle(
                                        fontSize: 30,
                                        fontWeight: FontWeight.w900,
                                        color: mutedColor.withValues(
                                          alpha: 0.35,
                                        ),
                                      ),
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            vertical: 4,
                                          ),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Billing Cycle Segmented Control
                sectionCaption(context.l10n.billingCycle),
                buildSegmented(
                  items: [
                    for (final c in cycles) (c.$1, isAr ? c.$3 : c.$2),
                  ],
                  selectedId: _billingCycle,
                  onSelected: (val) => setState(() => _billingCycle = val),
                ),

                const SizedBox(height: 18),

                // Grouped Schedule & Details Card
                Container(
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(20),
                    border: (!isIOS || MediaQuery.highContrastOf(context))
                        ? Border.all(color: borderColor)
                        : null,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Builder(
                        builder: (rowCtx) => groupedRow(
                          icon: Icons.calendar_today_rounded,
                          label: context.l10n.nextRenewal,
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: subtleFill,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              dateFmt.format(_nextRenewal),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF09090B),
                              ),
                            ),
                          ),
                          onTap: () => _pickRenewalDate(rowCtx, isDark, isAr),
                        ),
                      ),
                      Divider(
                        height: isIOS ? 0.5 : 1,
                        thickness: isIOS ? 0.5 : null,
                        indent: isRtl ? 0 : 58,
                        endIndent: isRtl ? 58 : 0,
                        color: isIOS
                            ? borderColor
                            : borderColor.withValues(alpha: 0.7),
                      ),
                      groupedRow(
                        icon:
                            _selectedCategoryIcon ??
                            categories
                                .firstWhere(
                                  (c) => c.$1 == _categoryEn,
                                  orElse: () => categories.first,
                                )
                                .$3,
                        label: context.l10n.category3,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isAr ? _categoryAr : _categoryEn,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: mutedColor,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              appForwardIcon(isIOS: isIOS, isRtl: isRtl),
                              size: 18,
                              color: mutedColor,
                            ),
                          ],
                        ),
                        onTap: () async {
                          final picked = await _showGroupedCategoryPickerSheet(
                            isDark: isDark,
                            fallbackCategories: categories,
                          );
                          if (picked != null && mounted) {
                            setState(() {
                              _categoryEn = picked.en;
                              _categoryAr = picked.ar;
                              _selectedCategoryIcon = picked.icon;
                            });
                          }
                        },
                      ),
                      if (spendableAccounts.isNotEmpty) ...[
                        Divider(
                          height: isIOS ? 0.5 : 1,
                          thickness: isIOS ? 0.5 : null,
                          indent: isRtl ? 0 : 58,
                          endIndent: isRtl ? 58 : 0,
                          color: isIOS
                              ? borderColor
                              : borderColor.withValues(alpha: 0.7),
                        ),
                        groupedRow(
                          icon:
                              selectedAccount?.icon ??
                              Icons.account_balance_wallet_rounded,
                          label: context.l10n.paymentAccount,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                selectedAccount?.name ??
                                    (context.l10n.mainAccount),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: mutedColor,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                appForwardIcon(
                                  isIOS: isIOS,
                                  isRtl: isRtl,
                                ),
                                size: 18,
                                color: mutedColor,
                              ),
                            ],
                          ),
                          onTap: () async {
                            final picked = await _showOptionPickerSheet<String>(
                              title: context.l10n.paymentAccount,
                              isDark: isDark,
                              selectedValue: selectedAccount?.id ?? '',
                              options: [
                                for (final acc in spendableAccounts)
                                  (
                                    value: acc.id,
                                    label: acc.name,
                                    subtitle:
                                        '${MoneyFormatter.format(acc.balance)} ${acc.currency}',
                                    icon: acc.icon,
                                  ),
                              ],
                            );
                            if (picked != null && mounted) {
                              setState(() => _selectedAccountId = picked);
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Recording Mode Segmented Control
                sectionCaption(context.l10n.recordingMode),
                buildSegmented(
                  items: [
                    ('me', context.l10n.manualMe),
                    ('auto', context.l10n.autoAdd),
                  ],
                  selectedId: _whoAdds,
                  onSelected: (val) => setState(() => _whoAdds = val),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    _whoAdds == 'me'
                        ? (context.l10n.youConfirmEachRenewalManually)
                        : (context.l10n.automaticallyRecordedOnEachRenewal),
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: mutedColor,
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Notes Card
                Container(
                  decoration: BoxDecoration(
                    color: fieldBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: fieldBorder),
                  ),
                  child: TextField(
                    controller: _notesController,
                    cursorColor: cursorColor,
                    maxLines: 2,
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                    decoration: InputDecoration(
                      hintText: context.l10n.notesOptional2,
                      hintStyle: TextStyle(color: mutedColor, fontSize: 14),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.all(14),
                    ),
                  ),
                ),
                ],
              ),
            ),
              AnimatedPositionedDirectional(
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOut,
                bottom: 16 + bottomArea,
                start: 20,
                end: 20,
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: canSubmit
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.45 : 0.16,
                              ),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ]
                        : null,
                  ),
                  child: FilledButton(
                    key: const ValueKey('sub_form_submit_btn'),
                    onPressed: canSubmit
                        ? () {
                            HapticFeedback.mediumImpact();
                            Navigator.of(context).pop(
                              SubscriptionServiceSelection(
                                preset: _selectedPreset,
                                isCustom: _isCustomService,
                                title: trimmedName,
                                amount: parsedAmount,
                                currency: _currency,
                                billingCycle: _billingCycle,
                                nextRenewalDate: _nextRenewal,
                                categoryName: _categoryEn,
                                accountId: selectedAccount?.id,
                                whoAdds: _whoAdds,
                                icon: _selectedPreset?.fallbackIcon ??
                                    _customIcon,
                                notes: _notesController.text.trim().isEmpty
                                    ? null
                                    : _notesController.text.trim(),
                              ),
                            );
                          }
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryBg,
                      foregroundColor: primaryFg,
                      disabledBackgroundColor: isDark
                          ? const Color(0xFF27272A)
                          : const Color(0xFFE4E4E7),
                      disabledForegroundColor: isDark
                          ? const Color(0xFF71717A)
                          : const Color(0xFFA1A1AA),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(
                      context.l10n.addSubscription,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
            },
          ),
        ),
      ],
    );
  }
}
