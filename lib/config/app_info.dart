/// Everything that identifies this app, in one place.
///
/// Change links, credits and donation details here rather than in the screens
/// that show them. A link left empty hides the button that would open it.
class AppInfo {
  AppInfo._();

  static const String name = 'AniVerse';
  static const String packageId = 'com.sahanofc.aniverse';
  static const String betaPackageId = 'com.sahanofc.aniversebeta';

  static const String developer = 'Sahan Dissanayaka | SAHAN OFC';
  static const String developerUrl = '';
  static const String mainContributor = 'MOVIEHUB-DL OFC';
  static const String mainContributorUrl = '';

  /// Deep-link scheme. Must match AndroidManifest.xml and both Info.plist
  /// files, and [oauthRedirectUri] must be registered with every OAuth app.
  static const String scheme = 'aniverse';
  static const String oauthRedirectUri = '$scheme://callback';

  /// Repository the source and issue links open. App updates do not come from
  /// here; they come from the UPDATE_URL in `.env`.
  static const String repoSlug = 'Shan-droid770/AniVerse';
  static const String repoUrl = 'https://github.com/$repoSlug';
  static const String issuesUrl = '$repoUrl/issues';
  static const String rawUrl =
      'https://raw.githubusercontent.com/$repoSlug/main';
  static const String logoUrl = '$rawUrl/assets/images/logo.png';

  /// The project AniVerse is built on (MIT License).
  static const String upstreamName = 'AnymeX';
  static const String upstreamAuthor = 'RyanYuuki';
  static const String upstreamSlug = 'RyanYuuki/AnymeX';
  static const String upstreamUrl = 'https://github.com/$upstreamSlug';

  /// Where the shader pack and extra fonts are downloaded from. The same files
  /// are in this repo's assets/ folder, so switch to [rawUrl] once it is public.
  static const String assetHostUrl =
      'https://raw.githubusercontent.com/$upstreamSlug/main';

  // Community links. discordUrl and telegramUrl can also be changed after
  // release through github_assets/links.json.
  static const String discordUrl = '';
  static const String telegramUrl = '';
  static const String redditUrl = '';

  // Donations.
  static const String upiId = '';
  static const String paypalUrl = '';
  static const String supportAdUrl = '';

  static bool get hasDonations =>
      upiId.isNotEmpty || paypalUrl.isNotEmpty || supportAdUrl.isNotEmpty;
}
