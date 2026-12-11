import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'services/biggboss_storage.dart';
import 'services/biggboss_scraper.dart';
import 'services/download_service.dart';
import 'controls.dart';

enum LinkStatus { checking, valid, expired, none }

class Dashboard extends StatefulWidget {
  final VoidCallback? onGoHome;

  const Dashboard({super.key, this.onGoHome});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  late final WebViewController _web;
  late final BiggbossScraper _scraper;

  String _status = 'Ready to find episode link.';
  String? _result;
  String? _episode;
  bool _busy = false;
  int _progress = 0;

  String? _lastSavedEpisode;
  String? _lastSavedLink;
  LinkStatus _linkStatus = LinkStatus.none;

  // Episode Selection & Discovery
  List<EpisodeItem> _episodes = [];
  EpisodeItem? _selectedEpisode;
  bool _loadingEpisodes = false;
  static DateTime? _lastListFetchTime;

  @override
  void initState() {
    super.initState();

    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (value) {
          if (mounted) setState(() => _progress = value);
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame == true && mounted && !_busy) {
            setState(() => _status = 'Page load error: ${error.description}');
          }
        },
      ));

    _scraper = BiggbossScraper(
      webController: _web,
      onStatusChanged: (status) {
        if (mounted) setState(() => _status = status);
      },
      onProgressChanged: (progress) {
        if (mounted) setState(() => _progress = progress);
      },
    );

    _initScreen();
  }

  Future<void> _initScreen() async {
    await _loadSavedHistory();

    // Smart Throttle: Auto-fetch if we have no episodes yet, OR if > 20 minutes
    // have passed since the last check. This guarantees morning (6 AM), afternoon,
    // or evening checks always find new episodes while avoiding spamming on frequent screen switches.
    final shouldFetch = _episodes.isEmpty ||
        _lastListFetchTime == null ||
        DateTime.now().difference(_lastListFetchTime!) > const Duration(minutes: 20);

    if (shouldFetch) {
      _loadEpisodeList();
    }
  }

  Future<void> _loadSavedHistory() async {
    final ep = await BiggbossStorage.getLastEpisode();
    final link = await BiggbossStorage.getLastScrapedLink();

    if (mounted) {
      setState(() {
        _lastSavedEpisode = ep;
        _lastSavedLink = link;
        _linkStatus = link != null ? LinkStatus.checking : LinkStatus.none;
      });
    }

    if (link != null) {
      final isAlive = await BiggbossStorage.checkLinkAlive(link);
      if (mounted) {
        setState(() {
          _linkStatus = isAlive ? LinkStatus.valid : LinkStatus.expired;
        });
      }
    }
  }

  Future<void> _loadEpisodeList() async {
    if (_busy || _loadingEpisodes) return;
    if (mounted) setState(() => _loadingEpisodes = true);

    final list = await _scraper.fetchEpisodeList();
    _lastListFetchTime = DateTime.now();

    if (!mounted) return;

    setState(() {
      _loadingEpisodes = false;
      if (list.isNotEmpty) {
        _episodes = list;
        // Default selection to the latest episode (first in list)
        _selectedEpisode = list.first;
      }
    });
  }

  Future<void> _startScrape({EpisodeItem? target}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _result = null;
      _episode = null;
      _status = 'Starting scraper…';
    });

    try {
      final chosen = target ?? _selectedEpisode;
      final res = await _scraper.scrapeEpisode(
        targetEpisode: chosen,
        maxAttempts: 3,
      );
      if (!mounted) return;

      setState(() {
        _result = res.downloadUrl;
        _episode = res.episode;
        _status = res.message ?? 'Process completed.';
      });

      await _loadSavedHistory();

      // Download directly if a new valid link was found
      if (res.downloadUrl != null && !res.isDuplicate) {
        await _download(res.downloadUrl!, res.episode ?? 'Bigg Boss 20');
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _status = error.toString().replaceFirst('Exception: ', '').replaceFirst('Bad state: ', '');
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _download(String url, String title) async {
    try {
      final started = await DownloadService.downloadFile(
        url: url,
        title: title,
        description: 'Bigg Boss Episode Video',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              started
                  ? 'Download started in Download Manager'
                  : 'Unable to start download directly. Falling back…',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Download failed: $e')),
        );
      }
    }
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Link copied to clipboard')),
      );
    }
  }

  Future<void> _share(String text, String? subject) async {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: subject ?? 'Episode link',
      ),
    );
  }

  String _truncateLink(String url) {
    if (url.length <= 42) return url;
    final uri = Uri.tryParse(url);
    final host = uri?.host ?? 'link';
    return '$host/...${url.substring(url.length - 14)}';
  }

  Widget _buildLinkStatusBadge() {
    switch (_linkStatus) {
      case LinkStatus.checking:
        return const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 10,
              height: 10,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.amber),
            ),
            SizedBox(width: 6),
            Text('Checking link…', style: TextStyle(fontSize: 10, color: Colors.amber)),
          ],
        );
      case LinkStatus.valid:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.green.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(4),
          ),
          child: const Text('Active', style: TextStyle(fontSize: 10, color: Colors.greenAccent)),
        );
      case LinkStatus.expired:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.red.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(4),
          ),
          child: const Text('Expired', style: TextStyle(fontSize: 10, color: Colors.redAccent)),
        );
      case LinkStatus.none:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final latestAvailable = _episodes.isNotEmpty ? _episodes.first.title : null;

    return Scaffold(
      appBar: AppBar(
        leading: widget.onGoHome != null
            ? IconButton(
                icon: const Icon(Icons.home),
                tooltip: 'Main Hub',
                onPressed: widget.onGoHome,
              )
            : null,
        title: const Text(
          'BB20 LINK FINDER',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Bigg Boss Settings',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const Controls()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(children: [
          SingleChildScrollView(
            padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 40),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: MediaQuery.of(context).size.height -
                    MediaQuery.of(context).padding.top -
                    MediaQuery.of(context).padding.bottom -
                    kToolbarHeight -
                    60,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xff1a1b22),
                        border: Border.all(color: const Color(0xffd6ae53), width: 2),
                        boxShadow: const [
                          BoxShadow(color: Color(0x443b2a0b), blurRadius: 18, spreadRadius: 2)
                        ],
                      ),
                      child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.remove_red_eye_outlined, size: 34, color: Color(0xffe4c36f)),
                        SizedBox(height: 2),
                        Text(
                          'BB 20',
                          style: TextStyle(
                            color: Color(0xfff2d991),
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'BIGG BOSS 20',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w900, letterSpacing: 1.5),
                    ),
                    const SizedBox(height: 4),
                    if (latestAvailable != null)
                      Text(
                        'Latest Released: $latestAvailable',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xffd6ae53),
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    else
                      Text(
                        'Episodes drop daily ~10:35 PM',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white54),
                      ),
                    const SizedBox(height: 16),

                    // Episode Selection Card (Dropdown)
                    Card(
                      color: const Color(0xff1a1b22),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.playlist_play, size: 20, color: Color(0xffd6ae53)),
                                const SizedBox(width: 8),
                                const Text(
                                  'Choose Episode',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                                const Spacer(),
                                if (_loadingEpisodes)
                                  const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xffd6ae53)),
                                  )
                                else
                                  InkWell(
                                    onTap: _loadEpisodeList,
                                    child: const Padding(
                                      padding: EdgeInsets.all(4),
                                      child: Row(
                                        children: [
                                          Icon(Icons.refresh, size: 14, color: Colors.white60),
                                          SizedBox(width: 4),
                                          Text('Refresh', style: TextStyle(fontSize: 11, color: Colors.white60)),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (_episodes.isEmpty && !_loadingEpisodes)
                              OutlinedButton.icon(
                                onPressed: _loadEpisodeList,
                                icon: const Icon(Icons.download, size: 16),
                                label: const Text('Load Episode List'),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: const Color(0xff101116),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.white24),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<EpisodeItem>(
                                    isExpanded: true,
                                    value: _selectedEpisode,
                                    hint: const Text('Select episode to download'),
                                    dropdownColor: const Color(0xff1a1b22),
                                    items: _episodes.map((item) {
                                      final isLatest = _episodes.isNotEmpty && item == _episodes.first;
                                      return DropdownMenuItem<EpisodeItem>(
                                        value: item,
                                        child: Row(
                                          children: [
                                            Text(
                                              item.title,
                                              style: TextStyle(
                                                fontWeight: isLatest ? FontWeight.bold : FontWeight.normal,
                                                color: isLatest ? const Color(0xfff2d991) : Colors.white,
                                              ),
                                            ),
                                            if (isLatest) ...[
                                              const SizedBox(width: 8),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xffd6ae53).withValues(alpha: 0.2),
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: const Text('LATEST', style: TextStyle(fontSize: 9, color: Color(0xffd6ae53))),
                                              ),
                                            ],
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val != null) setState(() => _selectedEpisode = val);
                                    },
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Scraper Live Status Card
                    Card(
                      color: const Color(0xff1a1b22),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(children: [
                              Icon(
                                _busy
                                    ? Icons.hourglass_top
                                    : (_result == null
                                        ? Icons.info_outline
                                        : Icons.check_circle_outline),
                                color: const Color(0xffe4c36f),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(_status, style: Theme.of(context).textTheme.bodyMedium),
                              ),
                            ]),
                            if (_busy) ...[
                              const SizedBox(height: 14),
                              LinearProgressIndicator(
                                value: _progress == 0 ? null : _progress / 100,
                              ),
                            ],
                            if (_result != null) ...[
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.black26,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.link, size: 16, color: Color(0xffd6ae53)),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        _truncateLink(_result!),
                                        style: const TextStyle(fontSize: 12, color: Colors.white70),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
                                FilledButton.icon(
                                  onPressed: () => _download(
                                    _result!,
                                    _episode ?? (_selectedEpisode?.title ?? 'Bigg Boss 20'),
                                  ),
                                  icon: const Icon(Icons.download),
                                  label: const Text('Download'),
                                ),
                                TextButton.icon(
                                  onPressed: () => _copy(_result!),
                                  icon: const Icon(Icons.copy),
                                  label: const Text('Copy'),
                                ),
                                TextButton.icon(
                                  onPressed: () => _share(_result!, _episode),
                                  icon: const Icon(Icons.share),
                                  label: const Text('Share'),
                                ),
                              ]),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (_lastSavedEpisode != null && _result == null) ...[
                      const SizedBox(height: 12),
                      Card(
                        color: const Color(0xff16171d),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.history, size: 18, color: Colors.white70),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Last Scraped: $_lastSavedEpisode',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  const Spacer(),
                                  _buildLinkStatusBadge(),
                                ],
                              ),
                              if (_lastSavedLink != null) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.black26,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    _truncateLink(_lastSavedLink!),
                                    style: const TextStyle(fontSize: 11, color: Colors.white54),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    if (_linkStatus == LinkStatus.valid)
                                      TextButton.icon(
                                        onPressed: () => _download(
                                          _lastSavedLink!,
                                          _lastSavedEpisode ?? 'Bigg Boss 20',
                                        ),
                                        icon: const Icon(Icons.download, size: 16),
                                        label: const Text('Download Last'),
                                      )
                                    else if (_linkStatus == LinkStatus.expired)
                                      TextButton.icon(
                                        onPressed: _busy ? null : () => _startScrape(),
                                        icon: const Icon(Icons.refresh, size: 16, color: Colors.amber),
                                        label: const Text('Link Expired • Re-scrape', style: TextStyle(color: Colors.amber)),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ]),
                  Padding(
                    padding: const EdgeInsets.only(top: 20, bottom: 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _busy ? null : () => _startScrape(),
                        icon: Icon(_busy ? Icons.hourglass_top : Icons.search),
                        label: Text(_busy
                            ? 'Finding episode…'
                            : (_selectedEpisode != null
                                ? 'Download ${_selectedEpisode!.title}'
                                : 'Find Latest Episode')),
                        style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            width: 1,
            height: 1,
            child: IgnorePointer(
              child: Opacity(opacity: 0, child: WebViewWidget(controller: _web)),
            ),
          ),
        ]),
      ),
    );
  }
}
