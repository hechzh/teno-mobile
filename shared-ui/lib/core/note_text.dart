import 'model.dart';

String noteGenerationLabel(Json data) {
  if (text(data['output_language']).isEmpty) return '';
  final zh = text(data['output_language']).startsWith('zh');
  final template = object(data['template_snapshot']);
  final title = text(template[zh ? 'title_zh' : 'title'] ?? template['title']);
  return zh
      ? '模板：$title · 输出语言：中文'
      : 'Template: $title · Output language: English';
}

String copyNoteText(Json data) => [
  if (noteGenerationLabel(data).isNotEmpty) noteGenerationLabel(data),
  editableNoteText(data),
].join('\n\n');

String _bullets(Json data, String key, String heading) {
  final values = data[key] as List? ?? const [];
  final items = values.map(
    (item) =>
        (item is Map
                ? text(item['title'] ?? item['text'] ?? item['task'])
                : text(item))
            .trim(),
  );
  final lines = items.where((v) => v.isNotEmpty).map((v) => '• $v');
  return lines.isEmpty ? '' : [heading, ...lines].join('\n');
}

String _prose(Json data, {required bool displayedSummary}) {
  final body = text(data['body']).trim();
  final intro = text(data['summary']).trim();
  final chapters = rows(
    data['chapters'],
  ).where((c) => text(c['title']).trim().isNotEmpty).toList();
  final hasSections =
      chapters.isNotEmpty &&
      chapters.every((c) => text(c['body']).trim().isNotEmpty);
  final isNarrative = data['schema_version'] == 'personal-notes-v2';
  if (!isNarrative && body.isNotEmpty) return body;
  final fromChapters =
      hasSections && (body.isEmpty || displayedSummary && isNarrative);
  final paragraphs = fromChapters
      ? chapters
            .map((c) => '${text(c['title']).trim()}\n${text(c['body']).trim()}')
            .join('\n\n')
      : body;
  return [
    if (intro.isNotEmpty && !paragraphs.contains(intro)) intro,
    if (paragraphs.isNotEmpty) paragraphs,
  ].join('\n\n');
}

/// The summary tab edits and copies its own text. Checklist items are edited separately.
String recordingSummaryText(Json data, {required String keyPointsHeading}) {
  final lang = text(data['output_language'] ?? data['language']);
  return [
    _prose(data, displayedSummary: true),
    if (data['schema_version'] == 'personal-notes-v2' ||
        text(data['body']).isEmpty)
      _bullets(
        data,
        'key_points',
        lang.isEmpty
            ? keyPointsHeading
            : lang.startsWith('zh')
            ? '要点'
            : 'Key points',
      ),
  ].where((part) => part.isNotEmpty).join('\n\n');
}

String editableNoteText(Json data) {
  if (data['schema_version'] != 'personal-notes-v2' &&
      text(data['body']).isNotEmpty) {
    return text(data['body']);
  }
  final zh = text(data['output_language'] ?? data['language']).startsWith('zh');
  return [
    _prose(data, displayedSummary: false),
    _bullets(data, 'key_points', zh ? '要点' : 'Key points'),
    _bullets(data, 'action_items', zh ? '行动项' : 'Next steps'),
  ].where((part) => part.isNotEmpty).join('\n\n');
}
