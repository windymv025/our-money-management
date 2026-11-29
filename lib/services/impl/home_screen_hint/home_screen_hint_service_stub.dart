import 'package:our_money/services/home_screen_hint_service.dart';

/// Outside the web there is no Safari: S5 never shows.
HomeScreenHintService createHomeScreenHintService() =>
    const NoHomeScreenHintService();
