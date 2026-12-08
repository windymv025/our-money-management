import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// How long the skeleton pulses before it stays still (DESIGN `skeleton`:
/// "pulse, stops after 5s").
const Duration skeletonPulseFor = Duration(seconds: 5);

/// How long one pulse of the skeleton takes, there and back.
const Duration skeletonPulsePeriod = Duration(milliseconds: 1600);

/// The lowest opacity of a pulsing skeleton block.
const double skeletonPulseMinOpacity = 0.5;

/// Height of the skeleton block standing in for the totals strip (DESIGN
/// `summary-strip` `minHeight`).
const double skeletonPeriodCardHeight = SummaryStripTokens.minHeight;

/// Height of the skeleton bar standing in for a day heading.
const double skeletonDayHeaderHeight = 20;

/// Height of the skeleton block standing in for a transaction row (DESIGN
/// `transaction-row` `minHeight`).
const double skeletonRowHeight = TransactionRowTokens.minHeight;

/// The first-load skeleton of the book (DESIGN `skeleton`, UX-DR256):
/// `surface-container` blocks with `rounded.DEFAULT` corners laid out as
/// the real content, never a progress ring.
///
/// [BookSkeleton.new] stands in for S13 and S14: the totals strip, a day
/// heading, then four rows. [BookSkeleton.rows] stands in for [rowCount] rows
/// only (Home "Giao dịch gần đây"). The blocks pulse for
/// [skeletonPulseFor], then stay still; they never move under reduced
/// motion ([reduceMotionOf]). Screen readers read one label, "Đang tải
/// Sổ".
class BookSkeleton extends StatefulWidget {
  /// Creates the skeleton of the book.
  const new({super.key}) : rowCount = 4, withHeader = true;

  /// Creates the skeleton of [rowCount] rows.
  const new rows({super.key, required this.rowCount}) : withHeader = false;

  /// How many row blocks there are.
  final int rowCount;

  /// Whether the totals strip and the day heading come first.
  final bool withHeader;

  @override
  State<BookSkeleton> createState() => _BookSkeletonState();
}

class _BookSkeletonState extends State<BookSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: skeletonPulsePeriod,
  );
  Timer? _stop;

  @override
  void initState() {
    super.initState();
    _pulse.value = 1;
    _stop = Timer(skeletonPulseFor, _still);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotionOf(context) || !(_stop?.isActive ?? false)) {
      _still();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  /// Stops the pulse at full opacity.
  void _still() {
    _stop?.cancel();
    _pulse
      ..stop()
      ..value = 1;
  }

  @override
  void dispose() {
    _stop?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = context.appColors.surfaceContainer;
    Widget block(double height, {double? width}) => Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.base)),
      ),
    );
    return Semantics(
      container: true,
      label: l10n.bookLoading,
      excludeSemantics: true,
      child: FadeTransition(
        opacity: _pulse.drive(Tween(begin: skeletonPulseMinOpacity, end: 1)),
        child: Column(
          key: const ValueKey('book-skeleton'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.withHeader) ...[
              block(skeletonPeriodCardHeight),
              const SizedBox(height: AppSpacing.spaceLg),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: 0.6,
                  child: block(skeletonDayHeaderHeight),
                ),
              ),
              const SizedBox(height: AppSpacing.spaceSmMd),
            ],
            for (var i = 0; i < widget.rowCount; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.spaceXs),
              block(skeletonRowHeight),
            ],
          ],
        ),
      ),
    );
  }
}
