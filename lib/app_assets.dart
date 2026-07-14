/// Central place for all bundled asset paths used across the game.
class AppAssets {
  AppAssets._();

  static const String backgroundFarm = 'assets/Background_Farm.webp';
  static const String chicken = 'assets/Chicken.webp';
  static const String crow = 'assets/Crow.webp';
  static const String feather = 'assets/Feather.webp';
  static const String gameName = 'assets/Game_Name.webp';
  static const String goldenEgg = 'assets/Golden_Egg.webp';
  static const String hayBale = 'assets/Hay_Bale.webp';
  static const String horizontalLoading = 'assets/Horizontal_Loading.webp';
  static const String verticalLoading = 'assets/Vertical_Loading.webp';
  static const String icon = 'assets/Icon.png';

  /// Assets that should be warmed up before the game starts so gameplay is
  /// instant and the loading bar can reliably reach 100%.
  static const List<String> preloadAll = <String>[
    backgroundFarm,
    chicken,
    crow,
    feather,
    gameName,
    goldenEgg,
    hayBale,
    icon,
  ];
}
