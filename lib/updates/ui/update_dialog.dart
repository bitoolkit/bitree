import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../l10n/formats.dart';
import '../../l10n/l10n.dart';
import '../../ui/app_dialog.dart';
import '../../ui/design.dart';
import '../../ui/external_link.dart';
import '../../ui/selection_controls.dart';
import '../release.dart';

Future<void> showUpdateDialog(
  BuildContext context, {
  required List<AppRelease> releases,
  required bool preferDevelopment,
}) => showAppDialog<void>(
  context: context,
  builder: (_) =>
      UpdateDialog(releases: releases, preferDevelopment: preferDevelopment),
);

class UpdateDialog extends StatefulWidget {
  const UpdateDialog({
    super.key,
    required this.releases,
    required this.preferDevelopment,
  });

  final List<AppRelease> releases;
  final bool preferDevelopment;

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  int _selected = 0;

  AppRelease get _release => widget.releases[_selected];

  @override
  void initState() {
    super.initState();
    final preferred = widget.releases.indexWhere(
      (release) => release.isDevelopment == widget.preferDevelopment,
    );
    if (preferred != -1) _selected = preferred;
  }

  Future<void> _download() async {
    final l10n = context.l10n;
    final opened = await openExternalLink(
      context,
      _release.downloadUrl,
      failureTitle: l10n.unableOpenDownload,
    );
    if (opened && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final channel = _release.isDevelopment
        ? l10n.developmentBuild
        : l10n.stableBuild;
    final actionStyle = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
      ),
      textStyle: WidgetStatePropertyAll(
        theme.textTheme.labelMedium!.copyWith(fontSize: 13),
      ),
    );

    return AppDialog(
      title: Text(l10n.updateAvailable),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.releases.length > 1) ...[
            AppSegmentedControl<int>(
              options: {
                for (final (index, release) in widget.releases.indexed)
                  index: release.isDevelopment
                      ? l10n.developmentBuild
                      : l10n.stableBuild,
              },
              value: _selected,
              onChanged: (value) => setState(() => _selected = value),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Text(
            l10n.releaseVersion(channel, _release.version),
            style: theme.textTheme.titleMedium,
          ),
          if (localizedReleaseNotes(l10n, _release.notes) case final notes
              when notes.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            _ReleaseNotesBody(
              data: notes,
              onTapLink: (href) async {
                final uri = Uri.tryParse(href);
                if (uri == null) return;
                await openExternalLink(
                  context,
                  uri,
                  failureTitle: l10n.unableOpenLink,
                );
              },
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          style: actionStyle,
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.later),
        ),
        TextButton(
          style: actionStyle,
          onPressed: () => openExternalLink(
            context,
            _release.url,
            failureTitle: l10n.unableOpenReleasePage,
          ),
          child: Text(l10n.releasePage),
        ),
        FilledButton(
          style: actionStyle,
          onPressed: _download,
          child: Text(
            _release.isDevelopment
                ? l10n.downloadDevelopment
                : l10n.downloadStable,
          ),
        ),
      ],
    );
  }
}

/// Lightweight renderer for release-note Markdown (headings, bullets,
/// paragraphs, bold/italic/code, and clickable links) without pulling in a full
/// CommonMark engine.
class _ReleaseNotesBody extends StatefulWidget {
  const _ReleaseNotesBody({required this.data, required this.onTapLink});

  final String data;
  final Future<void> Function(String href) onTapLink;

  @override
  State<_ReleaseNotesBody> createState() => _ReleaseNotesBodyState();
}

class _ReleaseNotesBodyState extends State<_ReleaseNotesBody> {
  static final _inlinePattern = RegExp(
    r'\[([^\]]+)\]\(([^)\s]+)\)|\*\*([^*]+)\*\*|`([^`]+)`|\*([^*\n]+)\*',
  );

  final List<TapGestureRecognizer> _recognizers = [];

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  List<InlineSpan> _parseInline(
    String text,
    TextStyle baseStyle,
    ThemeData theme,
  ) {
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in _inlinePattern.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      if (match.group(1) case final label?) {
        final href = match.group(2)!;
        final recognizer = TapGestureRecognizer()
          ..onTap = () => widget.onTapLink(href);
        _recognizers.add(recognizer);
        spans.add(
          TextSpan(
            text: label,
            style: baseStyle.copyWith(
              color: theme.colorScheme.primary,
              decoration: TextDecoration.underline,
              decorationColor: theme.colorScheme.primary,
            ),
            recognizer: recognizer,
          ),
        );
      } else if (match.group(3) case final bold?) {
        spans.add(
          TextSpan(
            text: bold,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        );
      } else if (match.group(4) case final code?) {
        spans.add(
          TextSpan(
            text: code,
            style: baseStyle.copyWith(
              fontFamily: 'monospace',
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
        );
      } else if (match.group(5) case final italic?) {
        spans.add(
          TextSpan(
            text: italic,
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      }
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final theme = Theme.of(context);
    final bodyStyle = theme.textTheme.bodyMedium!;
    final blocks = <Widget>[];
    final paragraphLines = <String>[];

    void flushParagraph() {
      if (paragraphLines.isEmpty) return;
      final text = paragraphLines.join('\n');
      paragraphLines.clear();
      blocks.add(
        SelectableText.rich(
          TextSpan(
            style: bodyStyle,
            children: _parseInline(text, bodyStyle, theme),
          ),
        ),
      );
    }

    for (final rawLine in widget.data.replaceAll('\r\n', '\n').split('\n')) {
      final trimmed = rawLine.trim();
      if (trimmed.isEmpty) {
        flushParagraph();
        continue;
      }
      final headingMatch = RegExp(r'^(#{1,3})\s+(.+)$').firstMatch(trimmed);
      if (headingMatch != null) {
        flushParagraph();
        final level = headingMatch.group(1)!.length;
        final headingStyle = level == 1
            ? theme.textTheme.titleMedium!
            : theme.textTheme.titleSmall!;
        blocks.add(
          Padding(
            padding: EdgeInsets.only(top: blocks.isEmpty ? 0 : AppSpacing.xs),
            child: SelectableText.rich(
              TextSpan(
                style: headingStyle,
                children: _parseInline(
                  headingMatch.group(2)!,
                  headingStyle,
                  theme,
                ),
              ),
            ),
          ),
        );
        continue;
      }
      final bulletMatch = RegExp(r'^[-*]\s+(.+)$').firstMatch(trimmed);
      if (bulletMatch != null) {
        flushParagraph();
        blocks.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: Text('•', style: bodyStyle),
              ),
              Expanded(
                child: SelectableText.rich(
                  TextSpan(
                    style: bodyStyle,
                    children: _parseInline(
                      bulletMatch.group(1)!,
                      bodyStyle,
                      theme,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
        continue;
      }
      paragraphLines.add(trimmed);
    }
    flushParagraph();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < blocks.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.xs),
          blocks[i],
        ],
      ],
    );
  }
}
