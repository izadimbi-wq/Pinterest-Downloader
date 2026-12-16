import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AvaRahaApp());
}

class AvaRahaApp extends StatelessWidget {
  const AvaRahaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'آوا و رها',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6254C7),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF8F8FA),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFE5E5E9)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFE5E5E9)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFF6254C7), width: 1.5),
          ),
        ),
      ),
      home: const LinkHomePage(),
    );
  }
}

class LinkHomePage extends StatefulWidget {
  const LinkHomePage({super.key});

  @override
  State<LinkHomePage> createState() => _LinkHomePageState();
}

class _LinkHomePageState extends State<LinkHomePage> {
  static const MethodChannel _shareMethod = MethodChannel('com.izadimbi.pinterest_downloader/share');
  static const EventChannel _shareEvents = EventChannel('com.izadimbi.pinterest_downloader/share_events');

  final TextEditingController _linkController = TextEditingController();
  StreamSubscription<dynamic>? _shareSubscription;
  String? _message;
  bool _isValid = false;

  @override
  void initState() {
    super.initState();
    _shareSubscription = _shareEvents.receiveBroadcastStream().listen(
      (dynamic value) => _acceptSharedText(value?.toString()),
      onError: (_) {},
    );
    _loadInitialShare();
  }

  Future<void> _loadInitialShare() async {
    try {
      final value = await _shareMethod.invokeMethod<String>('getInitialSharedText');
      _acceptSharedText(value);
    } on PlatformException {
      // The app can still accept links through paste if native sharing is unavailable.
    }
  }

  void _acceptSharedText(String? raw) {
    if (!mounted || raw == null || raw.trim().isEmpty) return;
    final candidate = raw.trim().split(RegExp(r'\s+')).first;
    setState(() {
      _linkController.text = candidate;
      final service = _serviceForUrl(candidate);
      _isValid = service != null;
      _message = _isValid
          ? 'لینک $service از طریق اشتراک‌گذاری دریافت شد.'
          : 'متن اشتراک‌گذاری‌شده دریافت شد؛ لطفاً نشانی لینک را بررسی کنید.';
    });
  }

  @override
  void dispose() {
    _shareSubscription?.cancel();
    _linkController.dispose();
    super.dispose();
  }

  String? _serviceForUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    final host = uri.host.toLowerCase();
    if (host == 'pinterest.com' || host.endsWith('.pinterest.com') || host == 'pin.it') return 'Pinterest';
    if (host == 'instagram.com' || host.endsWith('.instagram.com')) return 'Instagram';
    if (host == 'youtube.com' || host.endsWith('.youtube.com') || host == 'youtu.be') return 'YouTube';
    if (host == 'tiktok.com' || host.endsWith('.tiktok.com')) return 'TikTok';
    if (host == 'facebook.com' || host.endsWith('.facebook.com') || host == 'fb.watch') return 'Facebook';
    if (host == 'x.com' || host.endsWith('.x.com') || host == 'twitter.com' || host.endsWith('.twitter.com')) return 'X';
    return null;
  }

  void _checkLink() {
    final value = _linkController.text.trim();
    final service = _serviceForUrl(value);
    final valid = service != null;
    setState(() {
      _isValid = valid;
      _message = value.isEmpty
          ? 'ابتدا لینک محتوا را وارد کنید.'
          : valid
              ? 'لینک $service شناسایی شد. پشتیبانی از دریافت محتوا برای این سرویس به‌صورت مرحله‌ای فعال می‌شود.'
              : 'این لینک از سرویس‌های شناخته‌شده پشتیبانی‌شده نیست.';
    });
  }

  Future<void> _pasteLink() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final value = data?.text?.trim();
    if (!mounted) return;
    if (value == null || value.isEmpty) {
      setState(() => _message = 'متنی در حافظه کپی‌شده وجود ندارد.');
      return;
    }
    _linkController.text = value;
    _checkLink();
  }

  void _clearLink() {
    _linkController.clear();
    setState(() {
      _message = null;
      _isValid = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'آوا و رها',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          centerTitle: true,
          backgroundColor: Colors.transparent,
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 184,
                        height: 184,
                        padding: const EdgeInsets.all(17),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFFF0EDFF),
                              Color(0xFFE5E0FF),
                              Color(0xFFF9F7FF),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF6254C7).withValues(alpha: 0.13),
                              blurRadius: 28,
                              spreadRadius: 2,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Image.asset(
                          'assest/1766602642474.jpg',
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.download_rounded,
                            size: 64,
                            color: Color(0xFF6254C7),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'دانلود از شبکه‌های اجتماعی',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'لینک محتوا را از برنامه موردنظر به اشتراک بگذارید یا اینجا وارد کنید.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.8,
                        color: Color(0xFF666670),
                      ),
                    ),
                    const SizedBox(height: 30),
                    TextField(
                      controller: _linkController,
                      keyboardType: TextInputType.url,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.left,
                      onChanged: (_) => setState(() {
                        _message = null;
                        _isValid = false;
                      }),
                      decoration: InputDecoration(
                        hintText: 'لینک Pinterest، Instagram، YouTube و ...',
                        hintStyle: const TextStyle(fontSize: 13),
                        prefixIcon: const Icon(Icons.link_rounded),
                        suffixIcon: IconButton(
                          tooltip: 'پاک کردن',
                          onPressed: _clearLink,
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _pasteLink,
                      icon: const Icon(Icons.content_paste_rounded),
                      label: const Text('چسباندن لینک کپی‌شده'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _checkLink,
                      icon: const Icon(Icons.search_rounded),
                      label: const Text('بررسی لینک'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFE60023),
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(54),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                    if (_message != null) ...[
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: _isValid
                              ? const Color(0xFFEAF7EF)
                              : const Color(0xFFFFF1F0),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _isValid
                                  ? Icons.check_circle_outline
                                  : Icons.info_outline,
                              color: _isValid
                                  ? const Color(0xFF21864A)
                                  : const Color(0xFFB5473C),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _message!,
                                style: const TextStyle(height: 1.6),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 28),
                    const Divider(),
                    const SizedBox(height: 12),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.share_rounded, size: 18, color: Color(0xFF777780)),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'برای اشتراک‌گذاری مستقیم، در Pinterest گزینه Share را بزنید و این برنامه را انتخاب کنید.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF777780),
                              fontSize: 12,
                              height: 1.7,
                            ),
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
      ),
    );
  }
}
