import 'dart:convert';

import 'package:excelcompare_core/excelcompare_core.dart';

import '../../domain/workflow.dart';

/// Serializes and deserializes [ComparisonResult], [FrozenPlan], [InputSnapshot],
/// [SheetPair], and [ComparisonConfiguration] metadata for SQLite persistence.
abstract final class SessionSerializer {
  static Map<String, Object?> serializeSnapshotMeta(InputSnapshot snap) => {
    'id': snap.id,
    'sheet_name': snap.sheetName,
    'full_validation': snap.fullValidation,
    'ocr_reviewed': snap.ocrReviewed,
    'warnings': snap.warnings,
    'fields': [
      for (final f in snap.fields) {'id': f.id, 'label': f.label},
    ],
    'record_ordinals': {
      for (final r in snap.records) r.id: r.ordinal,
    },
  };

  static Map<String, Object?> serializeConfigMeta(
    ComparisonConfiguration cfg,
  ) => {
    'mode': cfg.mode.name,
    'direction': cfg.direction.name,
    'keys': cfg.keys,
    'mappings': [
      for (final m in cfg.mappings) {'a': m.fieldA, 'b': m.fieldB},
    ],
    'rules': {
      for (final e in cfg.rules.entries)
        e.key: {
          'type': e.value.type.name,
          'trim': e.value.trim,
          'separatorA': e.value.separatorA,
          'separatorB': e.value.separatorB,
          'tolerance': e.value.tolerance,
          'webAuto': e.value.webAuto,
        },
    },
    'webPolicy': {
      'trimText': cfg.webPolicy.trimText,
      'caseSensitiveText': cfg.webPolicy.caseSensitiveText,
      'preserveLeadingZeros': cfg.webPolicy.preserveLeadingZeros,
      'caseSensitiveIdentifier': cfg.webPolicy.caseSensitiveIdentifier,
      'distinctNullZero': cfg.webPolicy.distinctNullZero,
      'treatOrdinalAsMetadata': cfg.webPolicy.treatOrdinalAsMetadata,
    },
    'mappingConfirmed': cfg.mappingConfirmed,
    'modeConfirmed': cfg.modeConfirmed,
    'policyConfirmed': cfg.policyConfirmed,
    'directionConfirmed': cfg.directionConfirmed,
  };

  static Map<String, Object?> buildPlanPayload({
    required ComparisonResult result,
    required ComparisonConfiguration config,
    required bool persistRawCellValues,
  }) => {
    'plan_id': result.plan.id,
    'revision': result.plan.revision,
    'warnings': result.warnings,
    'persist_raw': persistRawCellValues,
    'a': serializeSnapshotMeta(result.plan.a),
    'b': serializeSnapshotMeta(result.plan.b),
    'config': serializeConfigMeta(config),
    'sheet_pair': result.sheetPair == null
        ? null
        : {
            'a': result.sheetPair!.a,
            'b': result.sheetPair!.b,
            'nameA': result.sheetPair!.nameA,
            'nameB': result.sheetPair!.nameB,
            'method': result.sheetPair!.method,
            'score': result.sheetPair!.score,
          },
    'sheets': [
      for (final sr in result.sheetResults)
        {
          'id': sr.id,
          'matched_records': sr.matchedRecords,
          'duration_ms': sr.durationMs,
          'warnings': sr.warnings,
          'a': serializeSnapshotMeta(sr.plan.a),
          'b': serializeSnapshotMeta(sr.plan.b),
          'config': serializeConfigMeta(sr.plan.config),
          'sheet_pair': sr.sheetPair == null
              ? null
              : {
                  'a': sr.sheetPair!.a,
                  'b': sr.sheetPair!.b,
                  'nameA': sr.sheetPair!.nameA,
                  'nameB': sr.sheetPair!.nameB,
                  'method': sr.sheetPair!.method,
                  'score': sr.sheetPair!.score,
                },
        },
    ],
  };

  static TableRecord? parseStoredRecord(
    String? recordId,
    String? dataJson,
    int fallbackOrdinal,
  ) {
    if (recordId == null) return null;
    if (dataJson == null || dataJson.isEmpty) {
      return TableRecord(recordId, fallbackOrdinal, const {}, const {});
    }
    try {
      final decoded = jsonDecode(dataJson);
      if (decoded is Map<String, dynamic>) {
        if (decoded.containsKey('cells') && decoded['cells'] is Map) {
          final ord =
              (decoded['ordinal'] as num?)?.toInt() ?? fallbackOrdinal;
          final rawCells = decoded['cells'] as Map;
          final rawLocs = decoded['locations'] as Map?;
          return TableRecord(
            recordId,
            ord,
            {
              for (final e in rawCells.entries)
                e.key.toString(): SourceCell(
                  e.value == null ? CellKind.missing : CellKind.text,
                  rawLexeme: e.value?.toString(),
                ),
            },
            {
              if (rawLocs != null)
                for (final e in rawLocs.entries)
                  e.key.toString(): e.value?.toString() ?? '',
            },
          );
        } else {
          return TableRecord(
            recordId,
            fallbackOrdinal,
            {
              for (final e in decoded.entries)
                e.key: SourceCell(
                  e.value == null ? CellKind.missing : CellKind.text,
                  rawLexeme: e.value?.toString(),
                ),
            },
            const {},
          );
        }
      }
    } catch (_) {}
    return TableRecord(recordId, fallbackOrdinal, const {}, const {});
  }

  static SheetPair? deserializeSheetPair(Object? raw) {
    if (raw is! Map) return null;
    return SheetPair(
      (raw['a'] as num?)?.toInt(),
      (raw['b'] as num?)?.toInt(),
      raw['nameA'] as String?,
      raw['nameB'] as String?,
      (raw['method'] as String?) ?? 'restored',
      (raw['score'] as num?)?.toDouble() ?? 1.0,
    );
  }

  static InputSnapshot deserializeSnapshot(
    Object? raw,
    String fallbackId,
    List<TableRecord> fallbackRecords,
    List<CellDifference> sheetCells,
    bool isSideA,
  ) {
    final map = raw is Map ? raw : const <String, dynamic>{};
    final rawFields = map['fields'];
    final fields = <TableField>[];
    if (rawFields is List) {
      for (final f in rawFields) {
        if (f is Map) {
          final id = f['id']?.toString() ?? '';
          final label = f['label']?.toString() ?? id;
          if (id.isNotEmpty) fields.add(TableField(id, label));
        }
      }
    }
    if (fields.isEmpty) {
      final seen = <String>{};
      for (final c in sheetCells) {
        final fid = isSideA ? c.mapping.fieldA : c.mapping.fieldB;
        if (fid.isNotEmpty && seen.add(fid)) {
          fields.add(TableField(fid, fid));
        }
      }
    }
    final recordMap = <String, TableRecord>{
      for (final r in fallbackRecords) r.id: r,
    };
    final rawOrdinals = map['record_ordinals'];
    if (rawOrdinals is Map) {
      for (final e in rawOrdinals.entries) {
        final rid = e.key.toString();
        final ord = (e.value as num?)?.toInt() ?? 0;
        recordMap.putIfAbsent(
          rid,
          () => TableRecord(rid, ord, const {}, const {}),
        );
      }
    }
    final warnings = (map['warnings'] is List)
        ? (map['warnings'] as List).map((w) => w.toString()).toList()
        : const <String>[];
    return InputSnapshot(
      id: map['id']?.toString() ?? fallbackId,
      binding: ImportBinding(fallbackId, 1, 1, 1),
      fields: fields,
      records: recordMap.values,
      fullValidation: (map['full_validation'] as bool?) ?? true,
      ocrReviewed: (map['ocr_reviewed'] as bool?) ?? false,
      sheetName: map['sheet_name'] as String?,
      warnings: warnings,
    );
  }

  static ComparisonConfiguration deserializeConfig(
    Object? raw,
    List<CellDifference> sheetCells,
  ) {
    if (raw is! Map) {
      final seen = <String>{};
      final mappings = <FieldMapping>[];
      for (final c in sheetCells) {
        final key = '${c.mapping.fieldA}->${c.mapping.fieldB}';
        if (c.mapping.fieldA.isNotEmpty &&
            c.mapping.fieldB.isNotEmpty &&
            seen.add(key)) {
          mappings.add(c.mapping);
        }
      }
      return ComparisonConfiguration(
        mappings: mappings,
        mappingConfirmed: true,
        modeConfirmed: true,
        policyConfirmed: true,
        directionConfirmed: true,
      );
    }
    final modeName = raw['mode']?.toString() ?? '';
    final mode = MatchingMode.values.firstWhere(
      (m) => m.name == modeName,
      orElse: () => MatchingMode.positional,
    );
    final dirName = raw['direction']?.toString() ?? '';
    final direction = ComparisonDirection.values.firstWhere(
      (d) => d.name == dirName,
      orElse: () => ComparisonDirection.aToB,
    );
    final keys = (raw['keys'] is List)
        ? (raw['keys'] as List).map((k) => k.toString()).toList()
        : const <String>[];
    final mappings = <FieldMapping>[];
    if (raw['mappings'] is List) {
      for (final m in raw['mappings'] as List) {
        if (m is Map) {
          mappings.add(
            FieldMapping(
              m['a']?.toString() ?? '',
              m['b']?.toString() ?? '',
            ),
          );
        }
      }
    }
    final rules = <String, FieldRule>{};
    if (raw['rules'] is Map) {
      for (final e in (raw['rules'] as Map).entries) {
        final rMap = e.value;
        if (rMap is Map) {
          final tName = rMap['type']?.toString() ?? '';
          final semType = SemanticType.values.firstWhere(
            (t) => t.name == tName,
            orElse: () => SemanticType.freeText,
          );
          rules[e.key.toString()] = FieldRule(
            type: semType,
            trim: (rMap['trim'] as bool?) ?? false,
            separatorA: rMap['separatorA']?.toString() ?? '.',
            separatorB: rMap['separatorB']?.toString() ?? ',',
            tolerance: rMap['tolerance']?.toString() ?? '0',
            webAuto: (rMap['webAuto'] as bool?) ?? false,
          );
        }
      }
    }
    final wpRaw = raw['webPolicy'];
    final webPolicy = wpRaw is Map
        ? WebComparisonPolicy(
            trimText: (wpRaw['trimText'] as bool?) ?? true,
            caseSensitiveText: (wpRaw['caseSensitiveText'] as bool?) ?? true,
            preserveLeadingZeros:
                (wpRaw['preserveLeadingZeros'] as bool?) ?? true,
            caseSensitiveIdentifier:
                (wpRaw['caseSensitiveIdentifier'] as bool?) ?? true,
            distinctNullZero: (wpRaw['distinctNullZero'] as bool?) ?? true,
            treatOrdinalAsMetadata:
                (wpRaw['treatOrdinalAsMetadata'] as bool?) ?? true,
          )
        : const WebComparisonPolicy();
    return ComparisonConfiguration(
      mappings: mappings,
      rules: rules,
      mode: mode,
      keys: keys,
      direction: direction,
      webPolicy: webPolicy,
      mappingConfirmed: (raw['mappingConfirmed'] as bool?) ?? true,
      modeConfirmed: (raw['modeConfirmed'] as bool?) ?? true,
      policyConfirmed: (raw['policyConfirmed'] as bool?) ?? true,
      directionConfirmed: (raw['directionConfirmed'] as bool?) ?? true,
    );
  }
}
