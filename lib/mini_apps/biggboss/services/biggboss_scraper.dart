import 'dart:async';
import 'package:webview_flutter/webview_flutter.dart';
import 'biggboss_storage.dart';

class EpisodeItem {
  final String title;
  final String url;

  EpisodeItem({required this.title, required this.url});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EpisodeItem &&
          runtimeType == other.runtimeType &&
          title == other.title;

  @override
  int get hashCode => title.hashCode;
}

class ScrapeResult {
  final bool isDuplicate;
  final String? episode;
  final String? downloadUrl;
  final String? message;

  ScrapeResult({
    this.isDuplicate = false,
    this.episode,
    this.downloadUrl,
    this.message,
  });
}

class BiggbossScraper {
  final WebViewController webController;
  final void Function(String status) onStatusChanged;
  final void Function(int progress) onProgressChanged;

  BiggbossScraper({
    required this.webController,
    required this.onStatusChanged,
    required this.onProgressChanged,
  });

  Future<void> _go(String url, {Duration timeout = const Duration(seconds: 40)}) async {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !uri.hasScheme ||
        !{'http', 'https'}.contains(uri.scheme)) {
      throw StateError('Invalid web address: $url');
    }

    final stopwatch = Stopwatch()..start();
    await webController.loadRequest(uri);

    // Wait for document to reach interactive / complete state
    for (var i = 0; i < 60; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      try {
        final ready = await webController.runJavaScriptReturningResult(
            'document.readyState === "interactive" || document.readyState === "complete"');
        if (ready.toString() == 'true') {
          return;
        }
      } catch (_) {}

      if (stopwatch.elapsed > timeout) {
        throw TimeoutException(
          'Network speed is very slow or the page timed out while connecting ($url).',
        );
      }
    }
  }

  Future<String> _waitForLink(
    String script,
    String description, {
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final until = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(until)) {
      try {
        final value = await webController.runJavaScriptReturningResult(script);
        final link = _decodeJsString(value);
        if (link.startsWith('http://') || link.startsWith('https://')) {
          return link;
        }
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }
    throw TimeoutException(
      'Timed out waiting for $description. Network may be slow or verification may be required.',
    );
  }

  Future<String> _waitForText(
    String script,
    String description, {
    Duration timeout = const Duration(seconds: 45),
  }) async {
    final until = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(until)) {
      try {
        final value = await webController.runJavaScriptReturningResult(script);
        final text = _decodeJsString(value).trim();
        if (text.isNotEmpty) return text;
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    throw TimeoutException('Timed out while waiting for $description.');
  }

  Future<void> _clickWhenAvailable(
    String script,
    String description, {
    Duration timeout = const Duration(seconds: 45),
  }) async {
    final until = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(until)) {
      try {
        final clicked = _decodeJsString(
          await webController.runJavaScriptReturningResult(script),
        );
        if (clicked == 'true') return;
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    throw TimeoutException('Timed out waiting for $description.');
  }

  String _decodeJsString(Object value) {
    final raw = value.toString();
    if (raw == 'null' || raw == 'undefined') return '';
    if (raw.startsWith('"') && raw.endsWith('"')) {
      try {
        return raw
            .substring(1, raw.length - 1)
            .replaceAll(r'\/', '/')
            .replaceAll(r'\u0026', '&')
            .replaceAll(r'\u003d', '=');
      } catch (_) {
        return raw.substring(1, raw.length - 1);
      }
    }
    return raw;
  }

  /// Fetches the list of all available episodes from the main series page.
  /// Returns in reverse chronological order (latest episode first).
  Future<List<EpisodeItem>> fetchEpisodeList() async {
    try {
      final seriesUrl = await BiggbossStorage.getSeriesUrl();
      await _go(seriesUrl, timeout: const Duration(seconds: 25));

      final result = await webController.runJavaScriptReturningResult(r'''(() => {
        const items = [];
        const h3s = [...document.querySelectorAll('h3')];
        for (const h3 of h3s) {
          const a = h3.querySelector('a');
          if (!a) continue;
          const text = (a.innerText || a.textContent || '').trim();
          if (/ep[i]?sode\s*\d+/i.test(text)) {
            items.push(text + '|||' + a.href);
          }
        }
        return JSON.stringify(items);
      })()''');

      final rawStr = _decodeJsString(result);
      if (rawStr.isEmpty || rawStr == '[]') return [];

      final cleaned = rawStr.replaceAll(r'\"', '"');
      final list = <EpisodeItem>[];

      // Match items formatted as "TITLE|||URL"
      final regex = RegExp(r'"([^"|]+)\|\|\|([^"]+)"');
      for (final match in regex.allMatches(cleaned)) {
        final title = match.group(1)?.trim();
        final url = match.group(2)?.trim();
        if (title != null && url != null && url.startsWith('http')) {
          list.add(EpisodeItem(title: title, url: url));
        }
      }

      // Return reverse order (newest episode first)
      return list.reversed.toList();
    } catch (_) {
      return [];
    }
  }

  /// Scrapes the download link for a target episode.
  /// If [targetEpisode] is provided, scrapes directly from that episode's URL.
  /// If [targetEpisode] is null, scrapes the latest available episode.
  Future<ScrapeResult> scrapeEpisode({
    EpisodeItem? targetEpisode,
    int maxAttempts = 3,
  }) async {
    final seriesUrl = await BiggbossStorage.getSeriesUrl();
    final downloadAgain = await BiggbossStorage.getDownloadAgain();
    final lastEpisode = await BiggbossStorage.getLastEpisode();

    Exception? lastError;

    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        if (attempt > 1) {
          onStatusChanged('Retrying (Attempt $attempt of $maxAttempts)…');
          await Future<void>.delayed(const Duration(seconds: 2));
        }

        String episodeTitle;
        String episodePageUrl;

        if (targetEpisode != null) {
          episodeTitle = targetEpisode.title;
          episodePageUrl = targetEpisode.url;
        } else {
          onStatusChanged('Opening series page…');
          await _go(seriesUrl);

          onStatusChanged('Checking latest episode…');
          episodeTitle = await _waitForText('''(() => {
            const r = document.evaluate("//p[contains(., 'New Episodes Everyday')]/preceding-sibling::h3[1]//a[1]", document, null, XPathResult.FIRST_ORDERED_NODE_TYPE, null).singleNodeValue;
            return r?.innerText.trim() || null;
          })()''', 'the latest episode');

          // Check if duplicate for automatic latest scrape
          if (!downloadAgain &&
              lastEpisode != null &&
              lastEpisode.trim().isNotEmpty &&
              lastEpisode.trim().toLowerCase() == episodeTitle.trim().toLowerCase()) {
            final lastLink = await BiggbossStorage.getLastScrapedLink();
            return ScrapeResult(
              isDuplicate: true,
              episode: episodeTitle,
              downloadUrl: lastLink,
              message: 'No new episode found. (Already downloaded: $episodeTitle)',
            );
          }

          episodePageUrl = await _waitForLink('''(() => {
            const r = document.evaluate("//p[contains(., 'New Episodes Everyday')]/preceding-sibling::h3[1]//a[1]", document, null, XPathResult.FIRST_ORDERED_NODE_TYPE, null).singleNodeValue;
            return r?.href || null;
          })()''', 'the latest episode link');
        }

        // Step 1: Open episode page & click continue
        onStatusChanged('Opening $episodeTitle…');
        await _go(episodePageUrl);

        onStatusChanged('Waiting for Continue button…');
        await _clickWhenAvailable('''(() => {
          const controls = [...document.querySelectorAll('a, button, input[type="button"], input[type="submit"]')];
          const control = controls.find(x => {
            const text = (x.innerText || x.value || x.getAttribute('aria-label') || '').replace(/\\s+/g, ' ').trim();
            const style = getComputedStyle(x);
            const rect = x.getBoundingClientRect();
            return /click\\s*to\\s*continue/i.test(text) && style.display !== 'none' &&
              style.visibility !== 'hidden' && rect.width > 0 && rect.height > 0;
          });
          if (!control) return false;
          control.click();
          return true;
        })()''', 'the Click to Continue button');

        final linksPageUrl = await _waitForLink('''(() => {
          const a = [...document.querySelectorAll('a')].find(x => /get links/i.test(x.innerText));
          return a?.href || null;
        })()''', 'the Get Links button', timeout: const Duration(seconds: 90));

        // Step 2: 1080p Video Quality
        onStatusChanged('Opening video quality page…');
        await _go(linksPageUrl);
        final directQualityUrl = await _waitForLink('''(() => {
          const h = [...document.querySelectorAll('h3')].find(x => /1080p/i.test(x.innerText));
          const a = h && [...h.querySelectorAll('a')].find(x => /direct/i.test(x.innerText));
          return a?.href || null;
        })()''', 'the 1080p Direct link');

        // Step 3: Generate direct download link
        onStatusChanged('Opening direct-link page…');
        await _go(directQualityUrl);
        final serverPageUrl = await _waitForLink('''(() => {
          const a = document.querySelector('a#download') || [...document.querySelectorAll('a')].find(x => /generate direct download link/i.test(x.innerText));
          return a?.href || null;
        })()''', 'the generate download link');

        // Step 4: Server page
        onStatusChanged('Opening server page…');
        await _go(serverPageUrl);
        final finalPageUrl = await _waitForLink(r'''(() => {
          const a = document.querySelector('a.btn-danger') || [...document.querySelectorAll('a')].find(x => /10\s*gbps/i.test(x.innerText) || /pixel\.hubcloud\.ist/i.test(x.href));
          return a?.href || null;
        })()''', 'the server download link');

        // Step 5: Final video direct URL
        onStatusChanged('Finding final video URL…');
        await _go(finalPageUrl);
        final finalDownloadUrl = await _waitForLink('''(() => {
          const a = document.querySelector('#downloadBtn[href^="http"]');
          return a?.href || null;
        })()''', 'the final video URL');

        // Save successful scrape
        await BiggbossStorage.saveSuccessfulScrape(
          episode: episodeTitle,
          link: finalDownloadUrl,
        );

        return ScrapeResult(
          isDuplicate: false,
          episode: episodeTitle,
          downloadUrl: finalDownloadUrl,
          message: 'Found download link for $episodeTitle',
        );
      } catch (e) {
        lastError = e is Exception ? e : Exception(e.toString());
        if (attempt < maxAttempts) {
          onStatusChanged(
            'Failed on attempt $attempt: ${_explainError(lastError)}. Retrying…');
        }
      }
    }

    throw lastError ?? Exception('Failed after $maxAttempts attempts.');
  }

  static String _explainError(dynamic error) {
    final str = error.toString();
    if (str.contains('slow') || str.contains('timed out') || str.contains('TimeoutException')) {
      return 'Slow network or connection timed out';
    }
    if (str.contains('HandshakeException') || str.contains('SocketException')) {
      return 'Network connection failed. Please check internet connectivity';
    }
    return str.replaceFirst('Exception: ', '').replaceFirst('Bad state: ', '');
  }
}
