import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PinterestDownloaderApp());
}

class PinterestDownloaderApp extends StatelessWidget {
  const PinterestDownloaderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pinterest Downloader',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE60023),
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
            borderSide: const BorderSide(color: Color(0xFFE60023), width: 1.5),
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
    final candidate = raw.trim().split(RegExp(r'\\s+')).first;
    setState(() {
      _linkController.text = candidate;
      _isValid = _isPinterestUrl(candidate);
      _message = _isValid
          ? 'لینک از طریق اشتراک‌گذاری دریافت شد.'
          : 'متن اشتراک‌گذاری‌شده دریافت شد؛ لطفاً لینک Pinterest را بررسی کنید.';
    });
  }

  @override
  void dispose() {
    _shareSubscription?.cancel();
    _linkController.dispose();
    super.dispose();
  }

  bool _isPinterestUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return false;
    final host = uri.host.toLowerCase();
    return host == 'pinterest.com' ||
        host.endsWith('.pinterest.com') ||
        host == 'pin.it';
  }

  void _checkLink() {
    final value = _linkController.text.trim();
    final valid = _isPinterestUrl(value);
    setState(() {
      _isValid = valid;
      _message = value.isEmpty
          ? 'ابتدا لینک یک پین را وارد کنید.'
          : valid
              ? 'لینک شناسایی شد. مرحله دریافت محتوا در گام بعدی فعال می‌شود.'
              : 'این نشانی، لینک معتبر Pinterest به نظر نمی‌رسد.';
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
            'Pinterest Downloader',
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
                    Container(
                      width: 82,
                      height: 82,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFE8EC),
                        borderRadius: BorderRadius.circular(25),
                      ),
                      child: const Icon(
                        Icons.push_pin_rounded,
                        color: Color(0xFFE60023),
                        size: 43,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'دانلود از Pinterest',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'لینک پین را از Pinterest به اشتراک بگذارید یا اینجا وارد کنید.',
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
                        hintText: 'https://www.pinterest.com/pin/...',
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
