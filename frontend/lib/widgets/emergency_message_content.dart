import 'package:flutter/material.dart';

import '../core/app_theme.dart';

/// Whether a bot reply contains urgent escalation terms that warrant
/// showing the inline "Book Ambulance" action strip.
bool hasEmergencyActionTrigger(String text, {bool isGreeting = false}) {
  if (isGreeting) return false;
  return _actionTriggerRegex.hasMatch(text);
}

final RegExp _actionTriggerRegex = RegExp(
  r'\b(108|112|emergency|hospital)\b',
  caseSensitive: false,
);

final RegExp _escalationParagraphRegex = RegExp(
  r'\b(108|112|medical attention|emergency|hospital|doctor)\b',
  caseSensitive: false,
);

final RegExp _headingRegex = RegExp(r'^\s*#{1,6}\s+(.+?)\s*#*\s*$');
final RegExp _boldStepPrefixRegex = RegExp(r'^\s*\*\*(\d+[.)])\s+');
final RegExp _boldWrappedNumberRegex = RegExp(r'^\s*\*\*(\d+)[.)]\*\*\s*(.+)$');
final RegExp _numberedStepRegex = RegExp(r'^\s*(\d+)[.)]\s+(.+)$');
final RegExp _bulletRegex = RegExp(r'^\s*[-*•]\s+(.+)$');
final RegExp _boldStartTitleRegex = RegExp(
  r'^\*\*(.+?)\*\*\s*([:\-–—]?)\s*(.*)$',
);
final RegExp _plainColonTitleRegex = RegExp(r'^([^:\n]{2,55}?):\s+(.+)$');
final RegExp _boldSpanRegex = RegExp(r'\*\*(.+?)\*\*');
final RegExp _strayMarkdownRegex = RegExp(r'[*#]+');
final RegExp _multiSpaceRegex = RegExp(r' {2,}');

enum EmergencyBlockType { heading, step, bullet, paragraph }

class EmergencyMessageBlock {
  const EmergencyMessageBlock({
    required this.type,
    required this.text,
    this.stepNumber,
    this.stepTitle,
  });

  final EmergencyBlockType type;
  final String text;
  final String? stepNumber;
  final String? stepTitle;
}

class ParsedEmergencyMessage {
  const ParsedEmergencyMessage({
    required this.bodyBlocks,
    required this.escalationLines,
  });

  final List<EmergencyMessageBlock> bodyBlocks;
  final List<String> escalationLines;
}

/// Strips any stray `*` or `#` markdown markers and collapses repeated spaces.
String stripStrayMarkdown(String value) {
  final stripped = value.replaceAll(_strayMarkdownRegex, '');
  return stripped.replaceAll(_multiSpaceRegex, ' ');
}

/// Parses `**bold**` segments into [TextSpan]s while stripping any stray
/// `*` or `#` markdown markers.
List<TextSpan> parseFormattedSpans(
  String raw, {
  required TextStyle baseStyle,
  TextStyle? boldStyle,
}) {
  final effectiveBold =
      boldStyle ?? baseStyle.copyWith(fontWeight: FontWeight.w700);
  final spans = <TextSpan>[];
  var cursor = 0;

  for (final match in _boldSpanRegex.allMatches(raw)) {
    if (match.start > cursor) {
      final normal = stripStrayMarkdown(raw.substring(cursor, match.start));
      if (normal.isNotEmpty) {
        spans.add(TextSpan(text: normal, style: baseStyle));
      }
    }
    final boldText = stripStrayMarkdown(match.group(1) ?? '');
    if (boldText.isNotEmpty) {
      spans.add(TextSpan(text: boldText, style: effectiveBold));
    }
    cursor = match.end;
  }

  if (cursor < raw.length) {
    final trailing = stripStrayMarkdown(raw.substring(cursor));
    if (trailing.isNotEmpty) {
      spans.add(TextSpan(text: trailing, style: baseStyle));
    }
  }

  if (spans.isEmpty) {
    final fallback = stripStrayMarkdown(raw);
    if (fallback.isNotEmpty) {
      spans.add(TextSpan(text: fallback, style: baseStyle));
    }
  }

  return spans;
}

(String?, String) _extractStepParts(String rawRest) {
  final trimmed = rawRest.trim();

  final boldMatch = _boldStartTitleRegex.firstMatch(trimmed);
  if (boldMatch != null) {
    final rawTitle = stripStrayMarkdown(boldMatch.group(1) ?? '').trim();
    final punctuation = boldMatch.group(2) ?? '';
    final rest = (boldMatch.group(3) ?? '').trim();
    if (rawTitle.isNotEmpty) {
      if (rest.isEmpty) {
        final innerColon = _plainColonTitleRegex.firstMatch(rawTitle);
        if (innerColon != null && !(innerColon.group(1) ?? '').contains('. ')) {
          final splitTitle = '${innerColon.group(1)!.trim()}:';
          final splitBody = (innerColon.group(2) ?? '').trim();
          return (splitTitle, splitBody);
        }
      }
      final title = punctuation == ':' && !rawTitle.endsWith(':')
          ? '$rawTitle:'
          : rawTitle;
      return (title, rest);
    }
  }

  final colonMatch = _plainColonTitleRegex.firstMatch(trimmed);
  if (colonMatch != null) {
    final candidate = colonMatch.group(1) ?? '';
    if (!candidate.contains('. ')) {
      final title = '${stripStrayMarkdown(candidate).trim()}:';
      final body = (colonMatch.group(2) ?? '').trim();
      if (title.length > 1) {
        return (title, body);
      }
    }
  }

  return (null, trimmed);
}

EmergencyMessageBlock _parseSingleLine(String line) {
  final headingMatch = _headingRegex.firstMatch(line);
  if (headingMatch != null) {
    return EmergencyMessageBlock(
      type: EmergencyBlockType.heading,
      text: headingMatch.group(1)!.trim(),
    );
  }

  final boldWrappedMatch = _boldWrappedNumberRegex.firstMatch(line);
  if (boldWrappedMatch != null) {
    final stepNum = boldWrappedMatch.group(1)!;
    final (title, body) = _extractStepParts(boldWrappedMatch.group(2)!);
    return EmergencyMessageBlock(
      type: EmergencyBlockType.step,
      stepNumber: stepNum,
      stepTitle: title,
      text: body,
    );
  }

  final normalizedLine = line.replaceFirstMapped(
    _boldStepPrefixRegex,
    (m) => '${m.group(1)} **',
  );
  final stepMatch = _numberedStepRegex.firstMatch(normalizedLine);
  if (stepMatch != null) {
    final stepNum = stepMatch.group(1)!;
    final (title, body) = _extractStepParts(stepMatch.group(2)!);
    return EmergencyMessageBlock(
      type: EmergencyBlockType.step,
      stepNumber: stepNum,
      stepTitle: title,
      text: body,
    );
  }

  final bulletMatch = _bulletRegex.firstMatch(line);
  if (bulletMatch != null) {
    return EmergencyMessageBlock(
      type: EmergencyBlockType.bullet,
      text: bulletMatch.group(1)!.trim(),
    );
  }

  return EmergencyMessageBlock(
    type: EmergencyBlockType.paragraph,
    text: line.trim(),
  );
}

/// Parses a bot reply into structured body blocks and trailing warning/escalation
/// lines suitable for rendering in a callout box.
ParsedEmergencyMessage parseEmergencyMessage(
  String rawText, {
  bool detectEscalation = true,
}) {
  final normalized = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final rawLines = normalized.split('\n');
  final blocks = <EmergencyMessageBlock>[];

  for (final rawLine in rawLines) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty) continue;
    final parsed = _parseSingleLine(trimmed);
    final cleanedPreview = stripStrayMarkdown(
      '${parsed.stepTitle ?? ''}${parsed.text}',
    ).trim();
    if (cleanedPreview.isEmpty) continue;
    blocks.add(parsed);
  }

  if (!detectEscalation || blocks.isEmpty) {
    return ParsedEmergencyMessage(
      bodyBlocks: blocks,
      escalationLines: const [],
    );
  }

  final escalationReversed = <String>[];
  var splitIndex = blocks.length;

  for (var i = blocks.length - 1; i >= 0; i--) {
    final block = blocks[i];
    if (block.type == EmergencyBlockType.step) {
      break;
    }

    final plain = stripStrayMarkdown(block.text).trim();
    final matchesEscalation = _escalationParagraphRegex.hasMatch(plain);
    final isIntroLabel =
        escalationReversed.isNotEmpty &&
        plain.endsWith(':') &&
        (block.type == EmergencyBlockType.heading ||
            block.type == EmergencyBlockType.paragraph);

    if (matchesEscalation || isIntroLabel) {
      escalationReversed.add(block.text);
      splitIndex = i;
    } else {
      break;
    }
  }

  return ParsedEmergencyMessage(
    bodyBlocks: blocks.sublist(0, splitIndex),
    escalationLines: escalationReversed.reversed.toList(),
  );
}

/// Clean formatted renderer for MediTree AI emergency bot replies.
/// Works reliably across Flutter Web and Android without raw markdown markers.
class EmergencyMessageContent extends StatelessWidget {
  const EmergencyMessageContent({
    super.key,
    required this.text,
    this.isGreeting = false,
  });

  final String text;
  final bool isGreeting;

  static const Color _slateText = Color(0xFF1E293B);
  static const Color _stepBadgeBg = Color(0xFFDDF6EE);
  static const Color _stepBadgeBorder = Color(0xFFB3E6D6);
  static const Color _stepBadgeText = Color(0xFF0A7A5D);
  static const Color _calloutBg = Color(0xFFFFF4F2);
  static const Color _calloutBorder = Color(0xFFF6C7BD);
  static const Color _calloutIcon = Color(0xFFC2410C);
  static const Color _calloutText = Color(0xFF7C2D12);

  static const TextStyle _bodyStyle = TextStyle(
    color: _slateText,
    fontSize: 13.5,
    height: 1.45,
    fontWeight: FontWeight.w400,
  );

  static const TextStyle _boldStyle = TextStyle(
    color: AppColors.ink,
    fontSize: 13.5,
    height: 1.45,
    fontWeight: FontWeight.w700,
  );

  @override
  Widget build(BuildContext context) {
    final parsed = parseEmergencyMessage(text, detectEscalation: !isGreeting);
    final children = <Widget>[];

    for (var i = 0; i < parsed.bodyBlocks.length; i++) {
      final block = parsed.bodyBlocks[i];
      if (i > 0) {
        final prev = parsed.bodyBlocks[i - 1];
        final double gap =
            (block.type == EmergencyBlockType.step &&
                prev.type == EmergencyBlockType.step)
            ? 10
            : (block.type == EmergencyBlockType.heading ? 12 : 8);
        children.add(SizedBox(height: gap));
      }
      children.add(_buildBlock(block));
    }

    if (parsed.escalationLines.isNotEmpty) {
      if (children.isNotEmpty) {
        children.add(const SizedBox(height: 12));
      }
      children.add(_buildEscalationCallout(parsed.escalationLines));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  Widget _buildBlock(EmergencyMessageBlock block) {
    switch (block.type) {
      case EmergencyBlockType.heading:
        return Text.rich(
          TextSpan(
            children: parseFormattedSpans(
              block.text,
              baseStyle: _boldStyle.copyWith(
                fontSize: 14,
                color: AppColors.ink,
              ),
              boldStyle: _boldStyle.copyWith(
                fontSize: 14,
                color: AppColors.ink,
              ),
            ),
          ),
        );
      case EmergencyBlockType.step:
        return _buildStepRow(block);
      case EmergencyBlockType.bullet:
        return _buildBulletRow(block.text);
      case EmergencyBlockType.paragraph:
        return Text.rich(
          TextSpan(
            children: parseFormattedSpans(
              block.text,
              baseStyle: _bodyStyle,
              boldStyle: _boldStyle,
            ),
          ),
        );
    }
  }

  Widget _buildStepRow(EmergencyMessageBlock block) {
    final title = block.stepTitle;
    final body = block.text;
    final spans = <TextSpan>[];

    if (title != null && title.isNotEmpty) {
      spans.add(TextSpan(text: title, style: _boldStyle));
      if (body.isNotEmpty) {
        spans.add(const TextSpan(text: ' ', style: _bodyStyle));
      }
    }
    if (body.isNotEmpty) {
      spans.addAll(
        parseFormattedSpans(body, baseStyle: _bodyStyle, boldStyle: _boldStyle),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          margin: const EdgeInsets.only(top: 1, right: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _stepBadgeBg,
            shape: BoxShape.circle,
            border: Border.all(color: _stepBadgeBorder),
          ),
          child: Text(
            block.stepNumber ?? '',
            style: const TextStyle(
              color: _stepBadgeText,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
        ),
        Expanded(child: Text.rich(TextSpan(children: spans))),
      ],
    );
  }

  Widget _buildBulletRow(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 6,
          height: 6,
          margin: const EdgeInsets.only(top: 7, left: 6, right: 10),
          decoration: const BoxDecoration(
            color: AppColors.deepTeal,
            shape: BoxShape.circle,
          ),
        ),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: parseFormattedSpans(
                text,
                baseStyle: _bodyStyle,
                boldStyle: _boldStyle,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEscalationCallout(List<String> lines) {
    const calloutBody = TextStyle(
      color: _calloutText,
      fontSize: 12.5,
      height: 1.4,
      fontWeight: FontWeight.w500,
    );
    const calloutBold = TextStyle(
      color: Color(0xFF991B1B),
      fontSize: 12.5,
      height: 1.4,
      fontWeight: FontWeight.w700,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _calloutBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _calloutBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.warning_amber_rounded,
              color: _calloutIcon,
              size: 18,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < lines.length; i++) ...[
                  if (i > 0) const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      children: parseFormattedSpans(
                        lines[i],
                        baseStyle: calloutBody,
                        boldStyle: calloutBold,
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
}
