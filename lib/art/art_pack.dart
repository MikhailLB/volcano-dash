// ============================================================
// ART PACK — asset path constants for veil (pit) screens
// ============================================================
// Assets live at `assets/` in the repo root, checked in with the
// white-part. Centralising the paths lets veil screens stay pure
// widgets and keeps asset swaps to a single edit.
// ============================================================

class ArtPack {
  ArtPack._();

  static const String loadingPortrait = 'assets/Vertical_loading_screen.webp';
  static const String loadingLandscape = 'assets/Horizontal_loading_screen.webp';

  static const String offlinePortrait = 'assets/Vertical_Nowifi_Screen.webp';
  static const String offlineLandscape = 'assets/Horizontal_Nowifi_Screen.webp';

  static const String alertPortrait = 'assets/Vertical_Notifications_Screen.webp';
  static const String alertLandscape = 'assets/Horizontal_Notification_Screen.webp';
}
