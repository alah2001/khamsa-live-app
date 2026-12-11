import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

/// 1) Hbess fichier matches.json f chi blast (GitHub raw, Supabase Storage, hosting...)
/// 2) Hot rabto hna. Bdl l-fichier w l-app kaybdl.
const kMatchesUrl = String.fromEnvironment('MATCHES_URL', defaultValue: 'PUT_YOUR_JSON_URL_HERE');

const yellow = Color(0xFFFFE600), green = Color(0xFF00E676);
const card = Color(0xFF1C1C1E), muted = Color(0xFF9A9A9F);

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'KHAMSA SPORT',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          useMaterial3: true,
          scaffoldBackgroundColor: Colors.black,
          colorScheme: const ColorScheme.dark(primary: yellow, secondary: green),
        ),
        builder: (c, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const HomePage(),
      );
}

class Match {
  final String home, away, competition, streamUrl;
  final String? homeLogo, awayLogo;
  final DateTime? kickoff;
  final bool live;
  Match.fromJson(Map<String, dynamic> j)
      : home = j['home'] ?? '',
        away = j['away'] ?? '',
        competition = j['competition'] ?? '',
        streamUrl = j['streamUrl'] ?? '',
        homeLogo = j['homeLogo'],
        awayLogo = j['awayLogo'],
        kickoff = DateTime.tryParse(j['kickoff'] ?? ''),
        live = j['live'] == true;
}

Future<List<Match>> loadMatches() async {
  if (kMatchesUrl.contains('PUT_YOUR')) throw 'config';
  final r = await http.get(Uri.parse(kMatchesUrl)).timeout(const Duration(seconds: 15));
  if (r.statusCode != 200) throw 'http ${r.statusCode}';
  final list = (jsonDecode(utf8.decode(r.bodyBytes))['matches'] as List)
      .map((e) => Match.fromJson(e as Map<String, dynamic>))
      .toList();
  list.sort((a, b) => (b.live ? 1 : 0).compareTo(a.live ? 1 : 0));
  return list.take(2).toList(); // joj matchat bs
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<List<Match>> _f = loadMatches();
  Future<void> _reload() async {
    final f = loadMatches();
    setState(() => _f = f);
    try { await f; } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: yellow,
          onRefresh: _reload,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            const Text.rich(TextSpan(children: [
              TextSpan(text: 'KHAMSA ', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
              TextSpan(text: 'SPORT', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: yellow)),
            ])),
            const Text('كرة القدم المغربية بتجربة جديدة', style: TextStyle(color: green)),
            const SizedBox(height: 24),
            FutureBuilder<List<Match>>(
              future: _f,
              builder: (c, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const Padding(
                      padding: EdgeInsets.only(top: 80),
                      child: Center(child: CircularProgressIndicator(color: yellow)));
                }
                if (s.hasError) {
                  final cfg = s.error == 'config';
                  return _Msg(
                      cfg ? 'خاصك تحط رابط ملف matches.json فـ main.dart' : 'ما قدرناش نحملو المباريات. تأكد من الإنترنت.',
                      onRetry: cfg ? null : _reload);
                }
                if (s.data!.isEmpty) return _Msg('ما كايناش مباريات دابا', onRetry: _reload);
                return Column(children: [for (final m in s.data!) _MatchTile(m)]);
              },
            ),
          ]),
        ),
      ),
    );
  }
}

class _Msg extends StatelessWidget {
  final String text;
  final VoidCallback? onRetry;
  const _Msg(this.text, {this.onRetry});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 60),
        child: Column(children: [
          const Icon(Icons.sports_soccer, size: 48, color: yellow),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('عاود')),
          ],
        ]),
      );
}

class _Logo extends StatelessWidget {
  final String name;
  final String? url;
  const _Logo(this.name, this.url);
  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(
          width: 56, height: 56,
          child: ClipOval(
            child: url == null
                ? Container(color: const Color(0xFF2A2A2D), alignment: Alignment.center,
                    child: Text(name.isEmpty ? '?' : name[0], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)))
                : CachedNetworkImage(imageUrl: url!, fit: BoxFit.contain,
                    errorWidget: (_, __, ___) => const Icon(Icons.shield, color: muted)),
          ),
        ),
        const SizedBox(height: 8),
        Text(name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ]);
}

class _MatchTile extends StatelessWidget {
  final Match m;
  const _MatchTile(this.m);
  @override
  Widget build(BuildContext context) {
    final t = m.kickoff?.toLocal();
    final time = t == null ? '' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final canPlay = m.streamUrl.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: card,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: canPlay
              ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerPage(m)))
              : null,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(children: [
              Row(children: [
                Expanded(child: Text(m.competition, style: const TextStyle(color: muted))),
                if (m.live)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: green, borderRadius: BorderRadius.circular(8)),
                    child: const Text('مباشر', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w800)),
                  ),
              ]),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: _Logo(m.home, m.homeLogo)),
                Text(time.isEmpty ? 'VS' : time,
                    style: const TextStyle(color: yellow, fontSize: 24, fontWeight: FontWeight.w900)),
                Expanded(child: _Logo(m.away, m.awayLogo)),
              ]),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: canPlay
                      ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerPage(m)))
                      : null,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(canPlay ? 'شاهد البث المباشر' : 'البث غير متوفر'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class PlayerPage extends StatefulWidget {
  final Match m;
  const PlayerPage(this.m, {super.key});
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  VideoPlayerController? _v;
  ChewieController? _c;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final v = VideoPlayerController.networkUrl(Uri.parse(widget.m.streamUrl));
      await v.initialize();
      _v = v;
      _c = ChewieController(
        videoPlayerController: v,
        autoPlay: true,
        isLive: widget.m.live,
        aspectRatio: v.value.aspectRatio == 0 ? 16 / 9 : v.value.aspectRatio,
        materialProgressColors: ChewieProgressColors(playedColor: yellow, handleColor: yellow),
      );
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _error = true);
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    _v?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    return Scaffold(
      appBar: AppBar(title: Text('${m.home} - ${m.away}'), backgroundColor: Colors.black),
      body: Center(
        child: _error
            ? Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.error_outline, size: 48, color: yellow),
                const SizedBox(height: 12),
                const Text('ما قدرناش نشغلو البث'),
                const SizedBox(height: 16),
                OutlinedButton(
                    onPressed: () => launchUrl(Uri.parse(m.streamUrl), mode: LaunchMode.externalApplication),
                    child: const Text('حل فـ المتصفح')),
              ])
            : _c == null
                ? const CircularProgressIndicator(color: yellow)
                : Chewie(controller: _c!),
      ),
    );
  }
}
