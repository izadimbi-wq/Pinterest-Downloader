import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AvaRahaApp());
}

class AvaRahaApp extends StatelessWidget {
  const AvaRahaApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'آوا و رها',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6254C7)),
          scaffoldBackgroundColor: const Color(0xFFF8F8FA),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE5E5E9)),
            ),
          ),
        ),
        home: const DownloaderHomePage(),
      );
}

enum MediaKind { image, video }

class PinterestMedia {
  const PinterestMedia({
    required this.url,
    required this.kind,
    required this.pageUrl,
    this.title,
  });

  final String url;
  final MediaKind kind;
  final String pageUrl;
  final String? title;
}

class DownloadRecord {
  const DownloadRecord({
    required this.name,
    required this.kind,
    required this.savedAt,
  });

  final String name;
  final String kind;
  final String savedAt;

  Map<String, dynamic> toJson() => {
        'name': name,
        'kind': kind,
        'savedAt': savedAt,
      };

  factory DownloadRecord.fromJson(Map<String, dynamic> json) => DownloadRecord(
        name: json['name'] as String? ?? 'Pinterest media',
        kind: json['kind'] as String? ?? 'image',
        savedAt: json['savedAt'] as String? ?? '',
      );
}

class DownloaderHomePage extends StatefulWidget {
  const DownloaderHomePage({super.key});

  @override
  State<DownloaderHomePage> createState() => _DownloaderHomePageState();
}

class _DownloaderHomePageState extends State<DownloaderHomePage> {
  static const MethodChannel _shareMethod =
      MethodChannel('com.izadimbi.pinterest_downloader/share');
  static const EventChannel _shareEvents =
      EventChannel('com.izadimbi.pinterest_downloader/share_events');

  final TextEditingController _linkController = TextEditingController();
  final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 20),
    receiveTimeout: const Duration(seconds: 45),
    followRedirects: true,
    maxRedirects: 8,
    headers: {
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/120.0 Mobile Safari/537.36',
      'Accept-Language': 'en-US,en;q=0.9',
    },
  ));

  StreamSubscription<dynamic>? _shareSubscription;
  PinterestMedia? _media;
  List<DownloadRecord> _history = [];
  String? _message;
  bool _busy = false;
  double _progress = 0;
  bool _downloading = false;

  @override
  void initState() {
    super.initState();
    _shareSubscription = _shareEvents.receiveBroadcastStream().listen(
      (dynamic value) => _acceptSharedText(value?.toString()),
      onError: (_) {},
    );
    _loadInitialShare();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final values = prefs.getStringList('download_history') ?? [];
    if (!mounted) return;
    setState(() {
      _history = values.map((value) {
        try {
          return DownloadRecord.fromJson(jsonDecode(value) as Map<String, dynamic>);
        } catch (_) {
          return null;
        }
      }).whereType<DownloadRecord>().toList();
    });
  }

  Future<void> _saveHistory(DownloadRecord record) async {
    _history.insert(0, record);
    if (_history.length > 50) _history = _history.take(50).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'download_history',
      _history.map((item) => jsonEncode(item.toJson())).toList(),
    );
    if (mounted) setState(() {});
  }

  Future<void> _loadInitialShare() async {
    try {
      final value = await _shareMethod.invokeMethod<String>('getInitialSharedText');
      _acceptSharedText(value);
    } on PlatformException {
      // Manual link entry remains available.
    }
  }

  void _acceptSharedText(String? raw) {
    if (!mounted || raw == null || raw.trim().isEmpty) return;
    final match = RegExp(r'https?://\S+', caseSensitive: false).firstMatch(raw);
    final candidate = (match?.group(0) ?? raw).replaceAll(RegExp(r'[),.]+$'), '');
    setState(() {
      _linkController.text = candidate;
      _media = null;
      _message = 'لینک دریافت شد؛ برای شناسایی رسانه، دکمه بررسی را بزنید.';
    });
  }

  bool _isPinterestUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return false;
    final host = uri.host.toLowerCase();
    return host == 'pin.it' ||
        host == 'pinterest.com' ||
        host.endsWith('.pinterest.com');
  }

  String? _meta(document, List<String> selectors) {
    for (final selector in selectors) {
      final value = document.querySelector(selector)?.attributes['content'];
      if (value != null && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  Future<void> _inspectLink() async {
    final input = _linkController.text.trim();
    if (!_isPinterestUrl(input)) {
      setState(() {
        _media = null;
        _message = 'فعلاً فقط لینک‌های Pinterest و pin.it پشتیبانی می‌شوند.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _media = null;
      _message = 'در حال بررسی صفحه و شناسایی فایل اصلی…';
    });

    try {
      final response = await _dio.get<String>(
        input,
        options: Options(responseType: ResponseType.plain),
      );
      final pageUrl = response.realUri.toString();
      final document = html_parser.parse(response.data ?? '');
      final videoUrl = _meta(document, [
        'meta[property="og:video:secure_url"]',
        'meta[property="og:video"]',
        'meta[name="twitter:player:stream"]',
      ]);
      final imageUrl = _meta(document, [
        'meta[property="og:image"]',
        'meta[name="twitter:image"]',
      ]);

      // Pinterest often embeds the actual MP4 URL in page JSON rather than
      // exposing it through Open Graph metadata.
      String? directVideo = videoUrl;
      final videoSource = document.querySelector('video source')?.attributes['src'] ??
          document.querySelector('video')?.attributes['src'];
      directVideo ??= videoSource;

      String normalizeEmbeddedUrl(String value) => value
          .replaceAll(r'\\u002F', '/')
          .replaceAll(r'\\/', '/')
          .replaceAll('&amp;', '&')
          .replaceAll('\\u003D', '=');

      if (directVideo == null || directVideo.isEmpty) {
        final scripts = document.querySelectorAll('script').map((e) => e.text).join('\\n');
        final patterns = <RegExp>[
          RegExp(r'"video_url"\\s*:\\s*"([^"]+)"', caseSensitive: false),
          RegExp(r'"url"\\s*:\\s*"(https?:\\\\?/\\\\?/[^"]+\\.mp4[^"]*)"', caseSensitive: false),
          RegExp(r'(https?:\\\\?/\\\\?/[^"\\s]+\\.mp4(?:\\?[^"\\s]*)?)', caseSensitive: false),
        ];
        for (final pattern in patterns) {
          final match = pattern.firstMatch(scripts);
          if (match != null) {
            directVideo = normalizeEmbeddedUrl(match.group(1)!);
            break;
          }
        }
      }

      final videoCandidate = directVideo == null
          ? null
          : normalizeEmbeddedUrl(directVideo);
      final candidate = videoCandidate != null &&
              (videoCandidate.startsWith('http') || videoCandidate.startsWith('//'))
          ? videoCandidate
          : imageUrl;
      if (candidate == null) {
        throw Exception(
          'فایل رسانه در اطلاعات عمومی این پین پیدا نشد؛ ممکن است خصوصی، محدود یا نیازمند ورود باشد.',
        );
      }

      final resolved = candidate.startsWith('//') ? 'https:$candidate' : candidate;
      final uri = Uri.tryParse(resolved);
      if (uri == null || !uri.hasScheme || !(uri.scheme == 'https' || uri.scheme == 'http')) {
        throw Exception('نشانی فایل رسانه معتبر نیست.');
      }

      final mediaPath = uri.path.toLowerCase();
      if (mediaPath.endsWith('.m3u8')) {
        throw Exception('این پین فقط جریان HLS ارائه می‌کند؛ دانلود مستقیم این قالب هنوز پشتیبانی نمی‌شود.');
      }
      final looksLikeVideo = videoCandidate != null &&
          (mediaPath.endsWith('.mp4') || mediaPath.contains('/video/'));
      final kind = looksLikeVideo ? MediaKind.video : MediaKind.image;

      if (!mounted) return;
      setState(() {
        _media = PinterestMedia(
          url: resolved,
          kind: kind,
          pageUrl: pageUrl,
          title: document.querySelector('title')?.text.trim(),
        );
        _message = kind == MediaKind.video
            ? 'ویدئو شناسایی شد. برای ذخیره در گالری دانلود را بزنید.'
            : 'تصویر شناسایی شد. برای ذخیره در گالری دانلود را بزنید.';
      });
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() => _message =
          'دریافت اطلاعات صفحه ناموفق بود: ${error.message ?? 'خطای شبکه'}');
    } catch (error) {
      if (!mounted) return;
      setState(() => _message = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _downloadMedia() async {
    final media = _media;
    if (media == null || _downloading) return;

    setState(() {
      _downloading = true;
      _progress = 0;
      _message = 'در حال دانلود فایل اصلی…';
    });

    try {
      final directory = await getTemporaryDirectory();
      final mediaPath = Uri.parse(media.url).path.toLowerCase();
      final extension = media.kind == MediaKind.video
          ? 'mp4'
          : mediaPath.endsWith('.png')
              ? 'png'
              : mediaPath.endsWith('.webp')
                  ? 'webp'
                  : mediaPath.endsWith('.gif')
                      ? 'gif'
                      : 'jpg';
      final filePath =
          '${directory.path}/avaraha_${DateTime.now().millisecondsSinceEpoch}.$extension';
      await _dio.download(
        media.url,
        filePath,
        onReceiveProgress: (received, total) {
          if (total > 0 && mounted) {
            setState(() => _progress = received / total);
          }
        },
        options: Options(
          headers: {'Referer': media.pageUrl},
          receiveTimeout: const Duration(minutes: 3),
        ),
      );

      final file = File(filePath);
      if (!await file.exists() || await file.length() < 1024) {
        throw Exception('فایل دریافتی معتبر نیست یا ناقص است.');
      }

      if (media.kind == MediaKind.video) {
        await Gal.putVideo(filePath, album: 'AvaRaha');
      } else {
        await Gal.putImage(filePath, album: 'AvaRaha');
      }

      await _saveHistory(DownloadRecord(
        name: media.kind == MediaKind.video ? 'Pinterest video.mp4' : 'Pinterest image.jpg',
        kind: media.kind.name,
        savedAt: DateTime.now().toIso8601String(),
      ));

      if (!mounted) return;
      setState(() => _message = 'دانلود کامل شد و فایل در گالری گوشی ذخیره شد.');
    } on GalException catch (error) {
      if (!mounted) return;
      setState(() => _message =
          'فایل دانلود شد، اما ذخیره در گالری انجام نشد: ${error.type.name}');
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() => _message =
          'دانلود ناموفق بود: ${error.message ?? 'خطای شبکه'}');
    } catch (error) {
      if (!mounted) return;
      setState(() => _message = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _pasteLink() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final value = data?.text?.trim();
    if (value == null || value.isEmpty) {
      setState(() => _message = 'لینکی در حافظه کپی‌شده وجود ندارد.');
      return;
    }
    _linkController.text = value;
    setState(() {
      _media = null;
      _message = 'لینک چسبانده شد؛ اکنون آن را بررسی کنید.';
    });
  }

  void _clearLink() {
    _linkController.clear();
    setState(() {
      _media = null;
      _message = null;
      _progress = 0;
    });
  }

  @override
  void dispose() {
    _shareSubscription?.cancel();
    _linkController.dispose();
    _dio.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('آوا و رها',
                style: TextStyle(fontWeight: FontWeight.w700)),
            centerTitle: true,
            backgroundColor: Colors.transparent,
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Center(
                  child: Image.asset(
                    'assest/1766602642474.jpg',
                    height: 104,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'دانلود از Pinterest',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'لینک پین را به اشتراک بگذارید یا اینجا وارد کنید.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF666670), height: 1.7),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _linkController,
                  keyboardType: TextInputType.url,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  onChanged: (_) => setState(() {
                    _media = null;
                    _message = null;
                  }),
                  decoration: InputDecoration(
                    hintText: 'https://www.pinterest.com/pin/…',
                    prefixIcon: const Icon(Icons.link),
                    suffixIcon: IconButton(
                      onPressed: _clearLink,
                      icon: const Icon(Icons.close),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _pasteLink,
                  icon: const Icon(Icons.content_paste),
                  label: const Text('چسباندن لینک'),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _busy || _downloading ? null : _inspectLink,
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.search),
                  label: Text(_busy ? 'در حال بررسی…' : 'شناسایی تصویر یا ویدئو'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: const Color(0xFF6254C7),
                    foregroundColor: Colors.white,
                  ),
                ),
                if (_media != null) ...[
                  const SizedBox(height: 18),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        Container(
                          height: 92,
                          alignment: Alignment.center,
                          color: const Color(0xFFF0EDFF),
                          child: Icon(
                            _media!.kind == MediaKind.video
                                ? Icons.play_circle_fill_rounded
                                : Icons.image_rounded,
                            size: 54,
                            color: const Color(0xFF6254C7),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _media!.kind == MediaKind.video
                                      ? 'ویدئوی Pinterest آماده دانلود است'
                                      : 'تصویر Pinterest آماده دانلود است',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                              const Icon(Icons.check_circle,
                                  color: Colors.green),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_downloading) ...[
                    LinearProgressIndicator(value: _progress == 0 ? null : _progress),
                    const SizedBox(height: 6),
                    Text(
                      _progress > 0
                          ? '${(_progress * 100).toStringAsFixed(0)}٪'
                          : 'در حال دریافت فایل…',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                  ],
                  FilledButton.icon(
                    onPressed: _downloading ? null : _downloadMedia,
                    icon: const Icon(Icons.download_rounded),
                    label: Text(_downloading ? 'در حال دانلود…' : 'دانلود و ذخیره در گالری'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      backgroundColor: const Color(0xFFE60023),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
                if (_message != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _message!.contains('ناموفق') ||
                              _message!.contains('نشد') ||
                              _message!.contains('محدود')
                          ? const Color(0xFFFFF1F0)
                          : const Color(0xFFEAF7EF),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(_message!, style: const TextStyle(height: 1.6)),
                  ),
                ],
                const SizedBox(height: 26),
                const Divider(),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Expanded(
                      child: Text('تاریخچه دانلودها',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    Text('${_history.length} فایل',
                        style: const TextStyle(color: Colors.grey)),
                  ],
                ),
                const SizedBox(height: 8),
                if (_history.isEmpty)
                  const Text('هنوز فایلی دانلود نشده است.',
                      style: TextStyle(color: Colors.grey))
                else
                  ..._history.take(8).map(
                        (item) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(item.kind == 'video'
                              ? Icons.videocam_outlined
                              : Icons.image_outlined),
                          title: Text(item.name),
                          subtitle: Text(item.savedAt.replaceFirst('T', ' ').split('.').first),
                          trailing: const Icon(Icons.check_circle,
                              color: Colors.green, size: 18),
                        ),
                      ),
              ],
            ),
          ),
        ),
      );
}
