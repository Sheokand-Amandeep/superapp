import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';

class BiggbossStorage {
  static const String _keySeriesUrl = 'biggboss_series_url';
  static const String _keyDownloadAgain = 'biggboss_download_again';
  static const String _keyLastEpisode = 'biggboss_last_episode';
  static const String _keyLastScrapedLink = 'biggboss_last_scraped_link';
  static const String _keyLastScrapedTimestamp = 'biggboss_last_scraped_timestamp';

  static const String defaultSeriesUrl =
      'https://new14.hdhub4u.cl/bigg-boss-season-20-webrip-hindi-full-series/';

  static Future<String> getSeriesUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final url = prefs.getString(_keySeriesUrl);
    if (url != null && url.trim().isNotEmpty) {
      return url.trim();
    }
    return defaultSeriesUrl;
  }

  static Future<void> setSeriesUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keySeriesUrl, url.trim());
  }

  static Future<bool> getDownloadAgain() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyDownloadAgain) ?? false;
  }

  static Future<void> setDownloadAgain(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyDownloadAgain, value);
  }

  static Future<String?> getLastEpisode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLastEpisode);
  }

  static Future<String?> getLastScrapedLink() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLastScrapedLink);
  }

  static Future<int?> getLastScrapedTimestamp() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyLastScrapedTimestamp);
  }

  /// Performs a live lightweight HTTP check to verify if the download link is valid or expired.
  /// Does NOT download the file payload (only fetches headers / single byte).
  static Future<bool> checkLinkAlive(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !{'http', 'https'}.contains(uri.scheme)) {
      return false;
    }

    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 6);

      // Attempt 1: HEAD request
      final headReq = await client.headUrl(uri);
      headReq.followRedirects = true;
      headReq.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');
      final headRes = await headReq.close();

      if (headRes.statusCode >= 200 && headRes.statusCode < 400) {
        return true;
      }

      // Attempt 2: If server refuses HEAD (405), fallback to Range GET for just 1 byte
      if (headRes.statusCode == 405) {
        final getReq = await client.getUrl(uri);
        getReq.followRedirects = true;
        getReq.headers.set(HttpHeaders.rangeHeader, 'bytes=0-0');
        getReq.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');
        final getRes = await getReq.close();
        return getRes.statusCode >= 200 && getRes.statusCode < 400;
      }

      return false;
    } catch (_) {
      return false;
    } finally {
      client?.close(force: true);
    }
  }

  static Future<void> saveSuccessfulScrape({
    required String episode,
    required String link,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLastEpisode, episode);
    await prefs.setString(_keyLastScrapedLink, link);
    await prefs.setInt(_keyLastScrapedTimestamp, DateTime.now().millisecondsSinceEpoch);
  }

  static Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyLastEpisode);
    await prefs.remove(_keyLastScrapedLink);
    await prefs.remove(_keyLastScrapedTimestamp);
  }
}
