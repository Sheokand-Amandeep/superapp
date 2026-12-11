import 'package:material_ui/material_ui.dart';
import 'services/biggboss_storage.dart';

class Controls extends StatefulWidget {
  const Controls({super.key});

  @override
  State<Controls> createState() => _ControlsState();
}

class _ControlsState extends State<Controls> {
  final TextEditingController _urlController = TextEditingController();
  bool _downloadAgain = false;
  String? _lastEpisode;
  String? _lastLink;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final url = await BiggbossStorage.getSeriesUrl();
    final downloadAgain = await BiggbossStorage.getDownloadAgain();
    final lastEp = await BiggbossStorage.getLastEpisode();
    final lastLnk = await BiggbossStorage.getLastScrapedLink();

    if (mounted) {
      setState(() {
        _urlController.text = url;
        _downloadAgain = downloadAgain;
        _lastEpisode = lastEp;
        _lastLink = lastLnk;
        _isLoading = false;
      });
    }
  }

  Future<void> _saveUrl() async {
    final newUrl = _urlController.text.trim();
    if (newUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid URL')),
      );
      return;
    }
    await BiggbossStorage.setSeriesUrl(newUrl);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Series URL saved successfully')),
      );
    }
  }

  Future<void> _resetDefaultUrl() async {
    _urlController.text = BiggbossStorage.defaultSeriesUrl;
    await BiggbossStorage.setSeriesUrl(BiggbossStorage.defaultSeriesUrl);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reset to default URL')),
      );
    }
  }

  Future<void> _toggleDownloadAgain(bool value) async {
    setState(() => _downloadAgain = value);
    await BiggbossStorage.setDownloadAgain(value);
  }

  Future<void> _clearHistory() async {
    await BiggbossStorage.clearHistory();
    if (mounted) {
      setState(() {
        _lastEpisode = null;
        _lastLink = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Download history cleared')),
      );
    }
  }

  String _truncateLink(String url) {
    if (url.length <= 42) return url;
    final uri = Uri.tryParse(url);
    final host = uri?.host ?? 'link';
    return '$host/...${url.substring(url.length - 16)}';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('BB20 CONTROLS & SETTINGS'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 60),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                color: const Color(0xff1a1b22),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Series Page URL',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xffd6ae53),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Change the main series link here if the domain or page changes in the future.',
                        style: TextStyle(fontSize: 13, color: Colors.white70),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _urlController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'https://...',
                          labelText: 'Main Series URL',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.tonal(
                              onPressed: _saveUrl,
                              child: const Text('Save URL'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: _resetDefaultUrl,
                            child: const Text('Reset Default'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                color: const Color(0xff1a1b22),
                child: SwitchListTile(
                  title: const Text('Download Again'),
                  subtitle: const Text(
                    'When enabled, scraper will re-download even if the latest episode was already scraped previously.',
                    style: TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                  value: _downloadAgain,
                  onChanged: _toggleDownloadAgain,
                ),
              ),
              const SizedBox(height: 16),
              Card(
                color: const Color(0xff1a1b22),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Last Scraped Information',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xffd6ae53),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Episode: ${_lastEpisode ?? "None yet"}',
                        style: const TextStyle(fontSize: 14),
                      ),
                      if (_lastLink != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black26,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Link: ${_truncateLink(_lastLink!)}',
                            style: const TextStyle(fontSize: 12, color: Colors.white70),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _lastEpisode == null ? null : _clearHistory,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Clear Saved History'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
