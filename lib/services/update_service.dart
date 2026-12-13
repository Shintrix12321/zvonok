import 'dart:convert';

import 'package:http/http.dart' as http;

/// Последний релиз приложения на GitHub.
class AppRelease {
  const AppRelease({required this.tag, required this.pageUrl, this.apkUrl});

  /// Тег релиза, например `v1.0.32`.
  final String tag;

  /// Страница релиза на GitHub.
  final String pageUrl;

  /// Прямая ссылка на APK, если он приложен к релизу.
  final String? apkUrl;

  /// Версия без префикса `v`: `1.0.32`.
  String get version => tag.replaceFirst(RegExp(r'^[vV]'), '');
}

class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Проверка новых версий через GitHub Releases.
class UpdateService {
  const UpdateService._();

  static const String _repo = 'Shintrix12321/zvonok';
  static const String _latest =
      'https://api.github.com/repos/$_repo/releases/latest';
  static const String _releases = 'https://github.com/$_repo/releases/latest';

  /// Запрашивает последний опубликованный релиз.
  static Future<AppRelease> fetchLatest() async {
    final response = await http
        .get(
          Uri.parse(_latest),
          headers: const {
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'Zvonok-App',
          },
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw UpdateException('GitHub ответил ${response.statusCode}');
    }

    final raw = jsonDecode(utf8.decode(response.bodyBytes));
    if (raw is! Map<String, dynamic>) {
      throw const UpdateException('Неожиданный ответ GitHub');
    }

    final tag = (raw['tag_name'] as String?)?.trim() ?? '';
    if (tag.isEmpty) {
      throw const UpdateException('В ответе GitHub нет версии');
    }

    final pageUrl = (raw['html_url'] as String?)?.trim();
    String? apkUrl;
    final assets = raw['assets'];
    if (assets is List) {
      for (final asset in assets) {
        if (asset is! Map) continue;
        final name = asset['name'];
        final url = asset['browser_download_url'];
        if (name is String &&
            name.toLowerCase().endsWith('.apk') &&
            url is String) {
          apkUrl = url;
          break;
        }
      }
    }

    return AppRelease(
      tag: tag,
      pageUrl: (pageUrl == null || pageUrl.isEmpty) ? _releases : pageUrl,
      apkUrl: apkUrl,
    );
  }

  /// Сравнивает версии вида `1.0.31` и `v1.0.32`.
  ///
  /// Возвращает отрицательное число, если [a] старше [b], и положительное,
  /// если новее. Суффикс `+build` игнорируется.
  static int compare(String a, String b) {
    final left = _parts(a);
    final right = _parts(b);
    final length = left.length > right.length ? left.length : right.length;
    for (var index = 0; index < length; index++) {
      final l = index < left.length ? left[index] : 0;
      final r = index < right.length ? right[index] : 0;
      if (l != r) return l.compareTo(r);
    }
    return 0;
  }

  /// `true`, если [candidate] новее установленной [current].
  static bool isNewer(String candidate, String current) {
    return compare(candidate, current) > 0;
  }

  static List<int> _parts(String version) {
    final clean = version
        .trim()
        .replaceFirst(RegExp(r'^[vV]'), '')
        .split('+')
        .first;
    return clean
        .split('.')
        .map(
          (part) => int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0,
        )
        .toList();
  }
}
