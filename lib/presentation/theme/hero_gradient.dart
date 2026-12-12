import 'package:flex_color_scheme/flex_color_scheme.dart' show FlexScheme;
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The `hero-card` gradient of the colour theme [scheme] (DESIGN `hero-card`):
/// radial, centred on the top end corner, from `on-primary-fixed-variant`
/// mixed with 12% white, through the plain colour at 45%, to the colour mixed
/// with 35% black.
///
/// It always uses the LIGHT scheme of the theme, in both modes, so the hero is
/// a dark surface everywhere and its text is white.
RadialGradient heroGradientOf(FlexScheme scheme) =>
    heroGradientFromBase(heroBaseOf(scheme));

/// The mid stop of the hero gradient of [scheme]: the light
/// `on-primary-fixed-variant`.
Color heroBaseOf(FlexScheme scheme) => AppColors.light
    .withColorScheme(colorSchemeFor(scheme, Brightness.light))
    .onPrimaryFixedVariant;

/// The hero gradient around the mid stop [base].
RadialGradient heroGradientFromBase(Color base) => RadialGradient(
  center: AlignmentDirectional.topEnd,
  radius: 1.2,
  colors: [
    Color.lerp(base, heroMixWhite, heroStartWhiteShare)!,
    base,
    Color.lerp(base, heroMixBlack, heroEndBlackShare)!,
  ],
  stops: const [0, 0.45, 1],
);

/// Opacity of the champagne hairline of the hero card (`hairlineOpacity`).
const double heroHairlineOpacity = 0.45;

/// A tiny hero card: the swatch of a colour theme in the theme picker (DESIGN
/// "Ô xem trước chủ đề"). A box with `rounded.DEFAULT` corners, the hero
/// gradient of [scheme] and a 1px champagne hairline.
class HeroSwatch extends StatelessWidget {
  /// Creates the swatch for [scheme].
  const new({super.key, required this.scheme, this.size = const Size(32, 24)});

  /// The colour theme the gradient comes from.
  final FlexScheme scheme;

  /// Size of the swatch.
  final Size size;

  @override
  Widget build(BuildContext context) {
    final accent = context.appColors.heroAccent;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: heroGradientOf(scheme),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.base)),
        border: Border.all(
          color: accent.withValues(alpha: heroHairlineOpacity),
        ),
      ),
      child: SizedBox.fromSize(size: size),
    );
  }
}
