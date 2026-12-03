import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The note field of S11 with the DESIGN `note-suggestion` list under it
/// (FR-16, Story 3.15, EXPERIENCE HV-16).
///
/// While the field has the focus and is [enabled], the notes of
/// [suggestions] that match its text ([suggestNotes], at most 5) show right
/// under it, in the layout flow (not an overlay), so neither the system
/// keyboard nor the sticky Save bar covers them and they grow with the text
/// size. The matched part is bold.
///
/// - Tapping a row, or ↓/↑ then Enter, puts its note in the field, with the
///   cursor at the end and the focus kept; the list stays closed until the
///   text changes again. Esc closes it the same way, and S11 does not see
///   that Esc (the form stays open).
/// - The keys act only while the list shows: ↓/↑ move the chosen row (none
///   at first, no wrapping), Enter with no row chosen makes a new line as
///   before.
/// - Screen readers hear "N gợi ý" when the list changes; each row is a
///   button, `selected` when chosen.
///
/// The notes are household data and are never translated.
class NoteSuggestionField extends StatefulWidget {
  /// Creates the field on [controller] and [focusNode].
  const new({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.suggestions,
    required this.decoration,
    this.enabled = true,
  });

  /// The note text.
  final TextEditingController controller;

  /// The focus of the text field; the list handles its keys first.
  final FocusNode focusNode;

  /// The stored suggestions of the open household, used last first.
  final List<NoteSuggestion> suggestions;

  /// The decoration of the text field.
  final InputDecoration decoration;

  /// Whether the field takes input.
  final bool enabled;

  @override
  State<NoteSuggestionField> createState() => _NoteSuggestionFieldState();
}

class _NoteSuggestionFieldState extends State<NoteSuggestionField>
    with WidgetsBindingObserver {
  /// The text the list was closed for (filled in, or Esc); it shows again
  /// once the text differs.
  String? _closedFor;
  int? _chosen;
  String _text = '';
  bool _listShown = false;
  final GlobalKey _listKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _text = widget.controller.text;
    widget.controller.addListener(_textChanged);
    widget.focusNode
      ..addListener(_focusChanged)
      ..onKeyEvent = _onKey;
  }

  @override
  void didUpdateWidget(NoteSuggestionField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_textChanged);
      widget.controller.addListener(_textChanged);
      _text = widget.controller.text;
    }
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode
        ..removeListener(_focusChanged)
        ..onKeyEvent = null;
      widget.focusNode
        ..addListener(_focusChanged)
        ..onKeyEvent = _onKey;
    }
    final chosen = _chosen;
    if (chosen != null && chosen >= _matches.length) _chosen = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_textChanged);
    widget.focusNode.removeListener(_focusChanged);
    if (widget.focusNode.onKeyEvent == _onKey) {
      widget.focusNode.onKeyEvent = null;
    }
    super.dispose();
  }

  void _textChanged() {
    final text = widget.controller.text;
    // The cursor moved: nothing to change.
    if (text == _text) return;
    setState(() {
      _text = text;
      _chosen = null;
      // The list was closed for an earlier text: it shows again from now
      // on, even if the text comes back to that one.
      if (_closedFor != text) _closedFor = null;
    });
  }

  void _focusChanged() {
    setState(() {
      if (!widget.focusNode.hasFocus) _chosen = null;
    });
  }

  List<NoteSuggestionMatch> get _matches =>
      suggestNotes(widget.suggestions, widget.controller.text);

  bool _showsList(List<NoteSuggestionMatch> matches) =>
      widget.enabled &&
      widget.focusNode.hasFocus &&
      matches.isNotEmpty &&
      _closedFor != widget.controller.text;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final matches = _matches;
    if (!_showsList(matches)) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final chosen = _chosen;
    if (key == LogicalKeyboardKey.arrowDown) {
      setState(() {
        _chosen = chosen == null
            ? 0
            : (chosen + 1).clamp(0, matches.length - 1);
      });
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      if (chosen == null) return KeyEventResult.ignored;
      setState(() => _chosen = chosen > 0 ? chosen - 1 : 0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (chosen == null || chosen >= matches.length) {
        return KeyEventResult.ignored;
      }
      if (event is KeyDownEvent) _fill(matches[chosen].text);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) {
        setState(() {
          _closedFor = widget.controller.text;
          _chosen = null;
        });
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _fill(String text) {
    setState(() {
      _closedFor = text;
      _chosen = null;
      _text = text;
    });
    widget.controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    if (!widget.focusNode.hasFocus) widget.focusNode.requestFocus();
  }

  @override
  void didChangeMetrics() {
    // The system keyboard slides in after the field takes the focus, and
    // the Scaffold shrinks the form under it frame by frame: keep the list
    // in view while it moves.
    if (_listShown) _keepListVisible();
  }

  /// After this frame, scrolls the form so all of the list shows, above the
  /// system keyboard and the Save bar.
  void _keepListVisible() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final listContext = _listKey.currentContext;
      if (!mounted || listContext == null) return;
      final list = listContext.findRenderObject();
      if (list == null || !list.attached) return;
      Scrollable.maybeOf(listContext)?.position.ensureVisible(
        list,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches;
    final shows = _showsList(matches);
    if (shows && !_listShown) _keepListVisible();
    _listShown = shows;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('record-form-note'),
          controller: widget.controller,
          focusNode: widget.focusNode,
          enabled: widget.enabled,
          inputFormatters: [LengthLimitingTextInputFormatter(maxNoteLength)],
          minLines: 1,
          maxLines: 3,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          textCapitalization: TextCapitalization.sentences,
          decoration: widget.decoration,
        ),
        if (shows)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
            child: TextFieldTapRegion(
              key: _listKey,
              child: _SuggestionList(
                matches: matches,
                chosen: _chosen,
                onPick: _fill,
              ),
            ),
          ),
      ],
    );
  }
}

class _SuggestionList extends StatelessWidget {
  const new({
    required this.matches,
    required this.chosen,
    required this.onPick,
  });

  final List<NoteSuggestionMatch> matches;
  final int? chosen;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return Semantics(
      key: const ValueKey('record-note-suggestions'),
      container: true,
      liveRegion: true,
      label: l10n.recordNoteSuggestionCount(matches.length),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: context.appElevation.level2,
        ),
        child: Material(
          color: colors.surfaceContainerLowest,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, match) in matches.indexed)
                _SuggestionRow(
                  key: ValueKey('note-suggestion-$index'),
                  match: match,
                  chosen: index == chosen,
                  onTap: () => onPick(match.text),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const new({
    super.key,
    required this.match,
    required this.chosen,
    required this.onTap,
  });

  final NoteSuggestionMatch match;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final style = AppTypography.bodyMd.copyWith(color: colors.onSurface);
    final text = match.text;
    return Semantics(
      button: true,
      selected: chosen,
      label: text,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: chosen ? colors.surfaceContainerHigh : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          // The focus stays in the note field: the keys choose a row.
          canRequestFocus: false,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.spaceMd,
                vertical: AppSpacing.spaceSm,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: text.substring(0, match.matchStart)),
                      TextSpan(
                        text: text.substring(match.matchStart, match.matchEnd),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: text.substring(match.matchEnd)),
                    ],
                  ),
                  style: style,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
