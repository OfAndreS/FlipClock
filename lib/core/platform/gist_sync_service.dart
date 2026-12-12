import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/flipclock_models.dart';

/// Abstract GitHub Gist sync backend so [FlipClockEngine] can be cleanly tested.
abstract class GistSyncBackend {
  Future<SyncStatusInfo> getConfig();
  Future<SyncStatusInfo> saveConfig({
    String? token,
    String? gistId,
    bool setGistId = false,
    bool? autoSync,
  });
  Future<SyncStatusInfo> clearConfig();
  Future<SyncRunResult> runSync(Map<String, dynamic> localState);
}

class NoopGistSyncBackend implements GistSyncBackend {
  const NoopGistSyncBackend();

  @override
  Future<SyncStatusInfo> getConfig() async => const SyncStatusInfo();

  @override
  Future<SyncStatusInfo> saveConfig({
    String? token,
    String? gistId,
    bool setGistId = false,
    bool? autoSync,
  }) async => const SyncStatusInfo();

  @override
  Future<SyncStatusInfo> clearConfig() async => const SyncStatusInfo();

  @override
  Future<SyncRunResult> runSync(Map<String, dynamic> localState) async =>
      const SyncRunResult(ok: false, error: 'Sync desativado em modo de teste.');
}

class _SyncConfigStored {
  const _SyncConfigStored({
    this.token = '',
    this.gistId,
    this.autoSync = true,
    this.lastSyncedAt,
  });

  final String token;
  final String? gistId;
  final bool autoSync;
  final int? lastSyncedAt;

  Map<String, dynamic> toJson() => {
    'token': token,
    'gistId': gistId,
    'autoSync': autoSync,
    'lastSyncedAt': lastSyncedAt,
  };
}

/// GitHub Gist sync client 100% compatible with FlipClock v2.1.0's private
/// `flipclock-sync.json` file and conflict-free tombstone merge algorithm.
class GistSyncService implements GistSyncBackend {
  GistSyncService();

  static const String gistFilename = 'flipclock-sync.json';
  static const String _syncConfigKey = 'flipclock_sync_config_v1';

  static String maskToken(String token) {
    if (token.isEmpty) return '';
    if (token.length <= 8) return '••••••••';
    return '${token.substring(0, 4)}••••${token.substring(token.length - 4)}';
  }

  static SyncStatusInfo _toStatusInfo(_SyncConfigStored cfg) {
    return SyncStatusInfo(
      connected: cfg.token.isNotEmpty,
      maskedToken: maskToken(cfg.token),
      gistId: cfg.gistId,
      autoSync: cfg.autoSync,
      lastSyncedAt: cfg.lastSyncedAt,
    );
  }

  Future<_SyncConfigStored> _readRaw() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_syncConfigKey);
      if (raw == null || raw.isEmpty) return const _SyncConfigStored();
      final parsed = jsonDecode(raw) as Map<String, dynamic>;
      final token = parsed['token'] is String ? parsed['token'] as String : '';
      final rawGist = parsed['gistId'];
      final gistId = rawGist is String && rawGist.trim().isNotEmpty
          ? rawGist.trim()
          : null;
      final autoSync = parsed['autoSync'] != false;
      final lastSyncedAt = (parsed['lastSyncedAt'] as num?)?.toInt();
      return _SyncConfigStored(
        token: token,
        gistId: gistId,
        autoSync: autoSync,
        lastSyncedAt: lastSyncedAt,
      );
    } catch (_) {
      return const _SyncConfigStored();
    }
  }

  Future<void> _writeRaw(_SyncConfigStored cfg) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_syncConfigKey, jsonEncode(cfg.toJson()));
  }

  @override
  Future<SyncStatusInfo> getConfig() async {
    return _toStatusInfo(await _readRaw());
  }

  @override
  Future<SyncStatusInfo> saveConfig({
    String? token,
    String? gistId,
    bool setGistId = false,
    bool? autoSync,
  }) async {
    final current = await _readRaw();
    final nextGist = setGistId
        ? (gistId != null && gistId.trim().isNotEmpty ? gistId.trim() : null)
        : current.gistId;
    final next = _SyncConfigStored(
      token: token != null ? token.trim() : current.token,
      gistId: nextGist,
      autoSync: autoSync ?? current.autoSync,
      lastSyncedAt: current.lastSyncedAt,
    );
    await _writeRaw(next);
    return _toStatusInfo(next);
  }

  @override
  Future<SyncStatusInfo> clearConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_syncConfigKey);
    } catch (_) {
      // Ignore
    }
    return const SyncStatusInfo();
  }

  /// Exact port of FlipClock v2.1.0's `mergeStates` algorithm.
  static Map<String, dynamic> mergeStates(
    Map<String, dynamic> local,
    Map<String, dynamic>? remote,
  ) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (remote == null) {
      return {
        ...local,
        'updatedAt': (local['updatedAt'] as num?)?.toInt() ?? now,
      };
    }

    final localTs = (local['updatedAt'] as num?)?.toInt() ?? 0;
    final remoteTs = (remote['updatedAt'] as num?)?.toInt() ?? 0;
    final remoteNewer = remoteTs > localTs;

    final deletedSessionSet = <String>{
      if (local['deletedSessionIds'] is List)
        ...(local['deletedSessionIds'] as List).whereType<String>(),
      if (remote['deletedSessionIds'] is List)
        ...(remote['deletedSessionIds'] as List).whereType<String>(),
    };

    final deletedGroupSet = <String>{
      if (local['deletedGroupIds'] is List)
        ...(local['deletedGroupIds'] as List).whereType<String>(),
      if (remote['deletedGroupIds'] is List)
        ...(remote['deletedGroupIds'] as List).whereType<String>(),
    };

    final deletedPresetSet = <String>{
      if (local['deletedPresetIds'] is List)
        ...(local['deletedPresetIds'] as List).whereType<String>(),
      if (remote['deletedPresetIds'] is List)
        ...(remote['deletedPresetIds'] as List).whereType<String>(),
    };

    // Merge sessions by ID, respecting tombstones and newer-wins edits (e.g. notes)
    final sessionMap = <String, Map<String, dynamic>>{};
    final primarySessions = remoteNewer ? remote['sessions'] : local['sessions'];
    final secondarySessions = remoteNewer ? local['sessions'] : remote['sessions'];
    if (secondarySessions is List) {
      for (final s in secondarySessions.whereType<Map<String, dynamic>>()) {
        final id = s['id'];
        if (id is String && id.isNotEmpty && !deletedSessionSet.contains(id)) {
          sessionMap[id] = s;
        }
      }
    }
    if (primarySessions is List) {
      for (final s in primarySessions.whereType<Map<String, dynamic>>()) {
        final id = s['id'];
        if (id is String && id.isNotEmpty && !deletedSessionSet.contains(id)) {
          sessionMap[id] = s;
        }
      }
    }
    final mergedSessions = sessionMap.values.toList()
      ..sort(
        (a, b) => ((b['endedAt'] as num?)?.toInt() ?? 0).compareTo(
          (a['endedAt'] as num?)?.toInt() ?? 0,
        ),
      );

    // Merge groups by ID, newer timestamp wins name/color edits
    final groupMap = <String, Map<String, dynamic>>{};
    final primaryGroups = remoteNewer ? remote['groups'] : local['groups'];
    final secondaryGroups = remoteNewer ? local['groups'] : remote['groups'];
    if (secondaryGroups is List) {
      for (final g in secondaryGroups.whereType<Map<String, dynamic>>()) {
        final id = g['id'];
        if (id is String && id.isNotEmpty && !deletedGroupSet.contains(id)) {
          groupMap[id] = g;
        }
      }
    }
    if (primaryGroups is List) {
      for (final g in primaryGroups.whereType<Map<String, dynamic>>()) {
        final id = g['id'];
        if (id is String && id.isNotEmpty && !deletedGroupSet.contains(id)) {
          groupMap[id] = g;
        }
      }
    }
    final mergedGroups = groupMap.values.toList();

    // Merge presets by ID, respecting tombstones and newer-wins edits
    final presetMap = <String, Map<String, dynamic>>{};
    final primaryPresets = remoteNewer ? remote['presets'] : local['presets'];
    final secondaryPresets = remoteNewer ? local['presets'] : remote['presets'];
    if (secondaryPresets is List) {
      for (final p in secondaryPresets.whereType<Map<String, dynamic>>()) {
        final id = p['id'];
        if (id is String && id.isNotEmpty && !deletedPresetSet.contains(id)) {
          presetMap[id] = p;
        }
      }
    }
    if (primaryPresets is List) {
      for (final p in primaryPresets.whereType<Map<String, dynamic>>()) {
        final id = p['id'];
        if (id is String && id.isNotEmpty && !deletedPresetSet.contains(id)) {
          presetMap[id] = p;
        }
      }
    }

    final localSettings = local['settings'] is Map<String, dynamic>
        ? local['settings'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final remoteSettings = remote['settings'] is Map<String, dynamic>
        ? remote['settings'] as Map<String, dynamic>
        : const <String, dynamic>{};

    final deletedSessionsList = deletedSessionSet.toList();
    final deletedGroupsList = deletedGroupSet.toList();
    final deletedPresetsList = deletedPresetSet.toList();

    return {
      'presets': presetMap.values.toList(),
      'activePresetId': remoteNewer
          ? (remote['activePresetId'] ?? local['activePresetId'])
          : local['activePresetId'],
      'customTimerMinutes': remoteNewer
          ? (remote['customTimerMinutes'] ?? local['customTimerMinutes'])
          : local['customTimerMinutes'],
      'groups': mergedGroups.isNotEmpty ? mergedGroups : local['groups'],
      'activeGroupId': remoteNewer
          ? (remote['activeGroupId'] ?? local['activeGroupId'])
          : local['activeGroupId'],
      'sessions': mergedSessions,
      'deletedSessionIds': deletedSessionsList.length > 1000
          ? deletedSessionsList.sublist(deletedSessionsList.length - 1000)
          : deletedSessionsList,
      'deletedGroupIds': deletedGroupsList.length > 200
          ? deletedGroupsList.sublist(deletedGroupsList.length - 200)
          : deletedGroupsList,
      'deletedPresetIds': deletedPresetsList.length > 200
          ? deletedPresetsList.sublist(deletedPresetsList.length - 200)
          : deletedPresetsList,
      'settings': remoteNewer
          ? {...localSettings, ...remoteSettings}
          : {...remoteSettings, ...localSettings},
      'updatedAt': math.max(math.max(localTs, remoteTs), now),
    };
  }

  Future<({int status, String body})> _githubRequest(
    String token,
    String url, {
    String method = 'GET',
    String? body,
    String? contentType,
  }) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    try {
      final uri = Uri.parse(url);
      final req = await client.openUrl(method, uri);
      req.headers.set('Accept', 'application/vnd.github+json');
      req.headers.set('Authorization', 'Bearer $token');
      req.headers.set('X-GitHub-Api-Version', '2022-11-28');
      req.headers.set('User-Agent', 'FlipClock/3.0');
      if (contentType != null) {
        req.headers.set('Content-Type', contentType);
      }
      if (body != null) {
        final bytes = utf8.encode(body);
        req.headers.contentLength = bytes.length;
        req.add(bytes);
      }
      final resp = await req.close().timeout(const Duration(seconds: 20));
      final respBody = await resp.transform(utf8.decoder).join();
      return (status: resp.statusCode, body: respBody);
    } finally {
      client.close(force: true);
    }
  }

  Future<String?> _findExistingFlipClockGist(String token) async {
    final res = await _githubRequest(
      token,
      'https://api.github.com/gists?per_page=100',
    );
    if (res.status < 200 || res.status >= 300) {
      if (res.status == 401) {
        throw const _SyncException('Token do GitHub inválido ou expirado.');
      }
      if (res.status == 403) {
        throw const _SyncException('Token sem permissão de "gist".');
      }
      throw _SyncException('Erro ao listar Gists (HTTP ${res.status}).');
    }
    final list = jsonDecode(res.body);
    if (list is! List) return null;
    for (final item in list) {
      if (item is Map<String, dynamic>) {
        final files = item['files'];
        if (files is Map && files.containsKey(gistFilename)) {
          final id = item['id'];
          if (id is String && id.isNotEmpty) return id;
        }
      }
    }
    return null;
  }

  @override
  Future<SyncRunResult> runSync(Map<String, dynamic> localState) async {
    final cfg = await _readRaw();
    if (cfg.token.isEmpty) {
      return const SyncRunResult(
        ok: false,
        error: 'Configure seu token do GitHub primeiro.',
      );
    }

    try {
      String? gistId = cfg.gistId;
      Map<String, dynamic>? remoteState;

      gistId ??= await _findExistingFlipClockGist(cfg.token);

      if (gistId != null) {
        final getRes = await _githubRequest(
          cfg.token,
          'https://api.github.com/gists/${Uri.encodeComponent(gistId)}',
        );
        if (getRes.status == 404) {
          gistId = null;
        } else if (getRes.status < 200 || getRes.status >= 300) {
          if (getRes.status == 401) {
            throw const _SyncException('Token do GitHub inválido ou expirado.');
          }
          if (getRes.status == 403) {
            throw const _SyncException('Token sem permissão de "gist".');
          }
          throw _SyncException('Falha ao ler Gist (HTTP ${getRes.status}).');
        } else {
          final gistData = jsonDecode(getRes.body);
          if (gistData is Map<String, dynamic>) {
            final files = gistData['files'];
            if (files is Map<String, dynamic>) {
              final fileEntry = files[gistFilename];
              if (fileEntry is Map<String, dynamic>) {
                var rawContent = (fileEntry['content'] as String?) ?? '';
                if (fileEntry['truncated'] == true &&
                    fileEntry['raw_url'] is String) {
                  final rawRes = await _githubRequest(
                    cfg.token,
                    fileEntry['raw_url'] as String,
                  );
                  if (rawRes.status >= 200 && rawRes.status < 300) {
                    rawContent = rawRes.body;
                  }
                }
                if (rawContent.trim().isNotEmpty) {
                  try {
                    final decoded = jsonDecode(rawContent);
                    if (decoded is Map<String, dynamic>) {
                      remoteState = decoded;
                    }
                  } catch (_) {
                    remoteState = null;
                  }
                }
              }
            }
          }
        }
      }

      final merged = mergeStates(localState, remoteState);
      final serialized = const JsonEncoder.withIndent('  ').convert(merged);

      if (gistId != null) {
        final patchRes = await _githubRequest(
          cfg.token,
          'https://api.github.com/gists/${Uri.encodeComponent(gistId)}',
          method: 'PATCH',
          contentType: 'application/json',
          body: jsonEncode({
            'description': 'FlipClock Sync Data (Privado)',
            'files': {
              gistFilename: {'content': serialized},
            },
          }),
        );
        if (patchRes.status < 200 || patchRes.status >= 300) {
          throw _SyncException(
            'Falha ao salvar no Gist (HTTP ${patchRes.status}).',
          );
        }
      } else {
        final createRes = await _githubRequest(
          cfg.token,
          'https://api.github.com/gists',
          method: 'POST',
          contentType: 'application/json',
          body: jsonEncode({
            'description': 'FlipClock Sync Data (Privado)',
            'public': false,
            'files': {
              gistFilename: {'content': serialized},
            },
          }),
        );
        if (createRes.status < 200 || createRes.status >= 300) {
          if (createRes.status == 401) {
            throw const _SyncException('Token do GitHub inválido.');
          }
          if (createRes.status == 403) {
            throw const _SyncException('Token sem permissão de "gist".');
          }
          throw _SyncException(
            'Falha ao criar Gist privado (HTTP ${createRes.status}).',
          );
        }
        final created = jsonDecode(createRes.body) as Map<String, dynamic>;
        gistId = created['id'] as String?;
      }

      final syncedAt = DateTime.now().millisecondsSinceEpoch;
      await _writeRaw(
        _SyncConfigStored(
          token: cfg.token,
          gistId: gistId,
          autoSync: cfg.autoSync,
          lastSyncedAt: syncedAt,
        ),
      );

      return SyncRunResult(
        ok: true,
        mergedState: merged,
        gistId: gistId,
        lastSyncedAt: syncedAt,
      );
    } on _SyncException catch (e) {
      return SyncRunResult(ok: false, error: e.message);
    } on SocketException {
      return const SyncRunResult(
        ok: false,
        error: 'Sem conexão com a internet.',
      );
    } catch (_) {
      return const SyncRunResult(
        ok: false,
        error: 'Erro inesperado na sincronização.',
      );
    }
  }
}

class _SyncException implements Exception {
  const _SyncException(this.message);
  final String message;
}
