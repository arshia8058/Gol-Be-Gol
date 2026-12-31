import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'widgets.dart';

/// News from GET /v1/news (ESPN-sourced, English articles — labeled
/// honestly). Transfers filter, offline cache, tap opens the article.
class NewsPage extends StatefulWidget {
  const NewsPage({super.key});
  @override
  State<NewsPage> createState() => _NewsPageState();
}

class _NewsPageState extends State<NewsPage> {
  String _topic = ''; // '' = all, 'transfers'
  NewsFeed? _feed;
  bool _loading = true;
  bool _error = false;
  bool _fromCache = false;
  DateTime? _savedAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    final cache = await NewsCache.load();
    try {
      final feed = await api.news(topic: _topic.isEmpty ? null : _topic);
      await cache.save(_topic, feed);
      if (!mounted) return;
      setState(() {
        _feed = feed;
        _loading = false;
        _fromCache = false;
      });
    } catch (_) {
      if (!mounted) return;
      final cached = cache.read(_topic);
      setState(() {
        _loading = false;
        if (cached != null && cached.feed.items.isNotEmpty) {
          _feed = cached.feed;
          _fromCache = true;
          _savedAt = cached.savedAt;
        } else {
          _error = true;
          _feed = null;
        }
      });
    }
  }

  void _setTopic(String topic) {
    if (topic == _topic) return;
    setState(() => _topic = topic);
    _load();
  }

  Future<void> _open(NewsItem item) async {
    final link = item.link;
    if (link == null || link.isEmpty) return;
    final uri = Uri.tryParse(link);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  String _when(BuildContext context, DateTime? at) {
    if (at == null) return '';
    final app = context.app;
    final local = inTz(at.toUtc(), app.tz);
    final date = displayDate(local, fa: app.fa, jalali: app.jalali);
    return '$date · ${two(local.hour, fa: app.fa)}:${two(local.minute, fa: app.fa)}';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.news)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(s.newsAll),
                  selected: _topic.isEmpty,
                  onSelected: (_) => _setTopic(''),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(s.newsTransfers),
                  selected: _topic == 'transfers',
                  onSelected: (_) => _setTopic('transfers'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 15,
                  color: context.muted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _feed?.attribution == null
                        ? s.newsSourceNote
                        : '${s.newsSourceNote} (${_feed!.attribution})',
                    style: TextStyle(fontSize: 11.5, color: context.muted),
                  ),
                ),
              ],
            ),
          ),
          if (_fromCache)
            Container(
              width: double.infinity,
              color: GColors.amber.withValues(alpha: 0.14),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                '${s.savedData}'
                '${_savedAt == null ? '' : ' · ${s.lastUpdated} ${two(_savedAt!.hour, fa: app.fa)}:${two(_savedAt!.minute, fa: app.fa)}'}',
                style: const TextStyle(fontSize: 12, color: GColors.amber),
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              color: context.accentFill,
              onRefresh: _load,
              child: _body(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    final app = context.app;
    final s = app.s;
    if (_loading && _feed == null) return const SkeletonList(count: 5);
    if (_error) {
      return ListView(
        children: [
          const SizedBox(height: 70),
          EmptyState(
            icon: Icons.cloud_off_rounded,
            title: s.loadError,
            hint: s.loadErrorHint,
            actionLabel: s.retry,
            onAction: _load,
          ),
        ],
      );
    }
    final items = _feed?.items ?? const <NewsItem>[];
    if (items.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 70),
          EmptyState(
            icon: Icons.newspaper_outlined,
            title: s.newsEmpty,
            hint: s.noDataHint,
            actionLabel: s.retry,
            onAction: _load,
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Appear(
            index: i,
            child: Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => _open(item),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: context.greenSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              item.source ?? 'ESPN',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: context.accentText,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _when(context, item.publishedAt),
                            style: TextStyle(
                              fontSize: 11,
                              color: context.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Article text is English; keep it LTR for readability.
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                height: 1.35,
                              ),
                            ),
                            if (item.description != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                item.description!,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.muted,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            Icons.open_in_new_rounded,
                            size: 15,
                            color: context.accentText,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            s.openArticle,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: context.accentText,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
