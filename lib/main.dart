import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:math_expressions/math_expressions.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(App(prefs: prefs));
}

class App extends StatelessWidget {
  const App({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFF030712);
    const cardBg = Color(0xFF0B1220);
    const border = Color(0xFF1F2937);
    const accent = Color(0xFF22D3EE);
    const accentSoft = Color(0xFF0E2230);

    final baseTheme = ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        primary: accent,
        onPrimary: Color(0xFF001018),
        secondary: Color(0xFF93C5FD),
        surface: cardBg,
        onSurface: Color(0xFFE2E8F0),
        surfaceContainerHighest: Color(0xFF111827),
      ),
      textTheme: ThemeData.dark().textTheme.apply(
        bodyColor: const Color(0xFFE2E8F0),
        displayColor: const Color(0xFFF8FAFC),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        foregroundColor: Color(0xFFE2E8F0),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: const CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Color(0xFF0F172A),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
          borderSide: BorderSide(color: Color(0xFF22D3EE)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardBg,
        indicatorColor: accentSoft,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected)
                ? accent
                : const Color(0xFF94A3B8),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith<Color?>(
            (states) => states.contains(WidgetState.selected)
                ? const Color(0xFF164E63)
                : const Color(0xFF0F172A),
          ),
          foregroundColor: WidgetStateProperty.resolveWith<Color?>(
            (_) => const Color(0xFFE2E8F0),
          ),
          side: const WidgetStatePropertyAll(BorderSide(color: border)),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(10)),
            ),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: const Color(0xFF001018),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFE2E8F0),
          side: const BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(color: border),
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Goofish Calc',
      theme: baseTheme,
      home: HomePage(prefs: prefs),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  static const _prefsKey = 'app_state_v1';
  static const _cbrUrl = 'https://www.cbr-xml-daily.ru/daily_json.js';
  static const _releasesApiUrl =
      'https://api.github.com/repos/zxzum/Goofish-Calculator/releases/latest';
  static const _releasesPageUrl =
      'https://github.com/zxzum/Goofish-Calculator/releases';
  static final RegExp _urlPattern = RegExp(
    'https?:\\/\\/[^\\s<>"\'）】」]+',
    caseSensitive: false,
  );
  static final RegExp _cjkPattern = RegExp(r'[\u4E00-\u9FFF]');
  static final RegExp _itemIdPattern = RegExp(
    r'(?:itemId=|item\?id=)(?<id>\d{8,})',
    caseSensitive: false,
  );
  static const Map<String, String> _browserHeaders = <String, String>{
    'user-agent':
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36',
    'accept-language': 'ru-RU,ru;q=0.9,en;q=0.8',
  };

  final _rubFmt = NumberFormat.currency(
    locale: 'ru_RU',
    symbol: '₽',
    decimalDigits: 2,
  );

  late final TextEditingController _itemNameCtrl;
  late final TextEditingController _itemPriceCnyCtrl;
  late final TextEditingController _insurancePercentCtrl;
  late final TextEditingController _commissionCnyCtrl;
  late final TextEditingController _shippingCnyPerKgCtrl;
  late final TextEditingController _weightKgCtrl;
  late final TextEditingController _deliveryRubCtrl;
  late final TextEditingController _otherRubCtrl;
  late final TextEditingController _manualRateCtrl;
  late final TextEditingController _goofishUrlCtrl;

  late final List<TextEditingController> _controllers;
  Timer? _saveDebounce;

  bool _insuranceEnabled = false;
  bool _commissionEnabled = true;
  bool _shippingEnabled = false;
  bool _useLiveRate = false;
  bool _isFetchingRate = false;
  bool _isParsing = false;
  bool _isTranslatingDescription = false;
  bool _isParserDetailsOpen = false;
  bool _isCheckingUpdate = false;
  int _tabIndex = 0;

  double? _liveRate;
  String _rateInfo = 'Ручной курс';
  String _parserStatus = 'Вставьте ссылку и нажмите "Парсить".';
  String _appVersion = '...';
  String _updateStatus = 'Нажмите "Проверить обновления".';

  ParsedItem? _parsedItem;
  ReleaseInfo? _releaseInfo;

  String _calcExpression = '';
  String _calcDisplay = '0';
  List<String> _calcHistory = <String>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _itemNameCtrl = TextEditingController(text: '');
    _itemPriceCnyCtrl = TextEditingController(text: '');
    _insurancePercentCtrl = TextEditingController(text: '2');
    _commissionCnyCtrl = TextEditingController(text: '250');
    _shippingCnyPerKgCtrl = TextEditingController(text: '0');
    _weightKgCtrl = TextEditingController(text: '1');
    _deliveryRubCtrl = TextEditingController(text: '0');
    _otherRubCtrl = TextEditingController(text: '0');
    _manualRateCtrl = TextEditingController(text: '12');
    _goofishUrlCtrl = TextEditingController(text: '');

    _controllers = <TextEditingController>[
      _itemNameCtrl,
      _itemPriceCnyCtrl,
      _insurancePercentCtrl,
      _commissionCnyCtrl,
      _shippingCnyPerKgCtrl,
      _weightKgCtrl,
      _deliveryRubCtrl,
      _otherRubCtrl,
      _manualRateCtrl,
      _goofishUrlCtrl,
    ];

    for (final controller in _controllers) {
      controller.addListener(_scheduleSave);
    }

    _loadState();
    unawaited(_loadAppVersion());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _saveState();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveDebounce?.cancel();
    _saveState();
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _scheduleSave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 350), _saveState);
    if (mounted) {
      setState(() {});
    }
  }

  void _loadState() {
    final raw = widget.prefs.getString(_prefsKey);
    if (raw == null) {
      return;
    }

    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      _itemNameCtrl.text = (data['itemName'] as String?) ?? '';
      _itemPriceCnyCtrl.text = (data['itemPriceCny'] as String?) ?? '';
      _insurancePercentCtrl.text = (data['insurancePercent'] as String?) ?? '2';
      _commissionCnyCtrl.text = (data['commissionCny'] as String?) ?? '250';
      _shippingCnyPerKgCtrl.text = (data['shippingCnyPerKg'] as String?) ?? '0';
      _weightKgCtrl.text = (data['weightKg'] as String?) ?? '1';
      _deliveryRubCtrl.text = (data['deliveryRub'] as String?) ?? '0';
      _otherRubCtrl.text = (data['otherRub'] as String?) ?? '0';
      _manualRateCtrl.text = (data['manualRate'] as String?) ?? '12';
      _goofishUrlCtrl.text = (data['goofishUrl'] as String?) ?? '';
      _insuranceEnabled = (data['insuranceEnabled'] as bool?) ?? false;
      _commissionEnabled = (data['commissionEnabled'] as bool?) ?? true;
      _shippingEnabled = (data['shippingEnabled'] as bool?) ?? false;
      _useLiveRate = (data['useLiveRate'] as bool?) ?? false;
      _tabIndex = (data['tabIndex'] as int?) ?? 0;
      _liveRate = (data['liveRate'] as num?)?.toDouble();
      _rateInfo = (data['rateInfo'] as String?) ?? _rateInfo;
      _parserStatus = (data['parserStatus'] as String?) ?? _parserStatus;
      _calcExpression = (data['calcExpression'] as String?) ?? '';
      _calcDisplay = (data['calcDisplay'] as String?) ?? '0';

      final history = data['calcHistory'];
      if (history is List) {
        _calcHistory = history.map((e) => '$e').toList();
      }

      final parsed = data['parsedItem'];
      if (parsed is Map<String, dynamic>) {
        _parsedItem = ParsedItem.fromJson(parsed);
      }

      setState(() {});
      if (_useLiveRate) {
        unawaited(_fetchLiveRate(showSnack: false));
      }
    } catch (_) {}
  }

  void _saveState() {
    final data = <String, dynamic>{
      'itemName': _itemNameCtrl.text,
      'itemPriceCny': _itemPriceCnyCtrl.text,
      'insurancePercent': _insurancePercentCtrl.text,
      'commissionCny': _commissionCnyCtrl.text,
      'shippingCnyPerKg': _shippingCnyPerKgCtrl.text,
      'weightKg': _weightKgCtrl.text,
      'deliveryRub': _deliveryRubCtrl.text,
      'otherRub': _otherRubCtrl.text,
      'manualRate': _manualRateCtrl.text,
      'goofishUrl': _goofishUrlCtrl.text,
      'insuranceEnabled': _insuranceEnabled,
      'commissionEnabled': _commissionEnabled,
      'shippingEnabled': _shippingEnabled,
      'useLiveRate': _useLiveRate,
      'tabIndex': _tabIndex,
      'liveRate': _liveRate,
      'rateInfo': _rateInfo,
      'parserStatus': _parserStatus,
      'calcExpression': _calcExpression,
      'calcDisplay': _calcDisplay,
      'calcHistory': _calcHistory,
      'parsedItem': _parsedItem?.toJson(),
    };
    unawaited(widget.prefs.setString(_prefsKey, jsonEncode(data)));
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) {
        return;
      }
      setState(() {
        _appVersion = '${info.version}+${info.buildNumber}';
      });
    } catch (_) {}
  }

  int _compareVersionStrings(String left, String right) {
    List<int> parseNumbers(String input) {
      return RegExp(r'\d+')
          .allMatches(input)
          .map((m) => int.tryParse(m.group(0) ?? '0') ?? 0)
          .toList();
    }

    final l = parseNumbers(left);
    final r = parseNumbers(right);
    final len = l.length > r.length ? l.length : r.length;
    for (var i = 0; i < len; i++) {
      final lv = i < l.length ? l[i] : 0;
      final rv = i < r.length ? r[i] : 0;
      if (lv > rv) {
        return 1;
      }
      if (lv < rv) {
        return -1;
      }
    }
    return 0;
  }

  Future<void> _checkUpdates() async {
    if (_isCheckingUpdate) {
      return;
    }
    setState(() {
      _isCheckingUpdate = true;
      _updateStatus = 'Проверяю latest release...';
    });

    try {
      final response = await http.get(
        Uri.parse(_releasesApiUrl),
        headers: <String, String>{
          ..._browserHeaders,
          'accept': 'application/vnd.github+json',
        },
      );
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final payload = jsonDecode(response.body);
      if (payload is! Map<String, dynamic>) {
        throw Exception('Неверный формат ответа GitHub');
      }
      final release = ReleaseInfo.fromGithub(payload);
      final isNewer =
          _compareVersionStrings(release.versionTag, _appVersion) > 0;
      if (!mounted) {
        return;
      }
      setState(() {
        _releaseInfo = release;
        _updateStatus = isNewer
            ? 'Доступно обновление: ${release.versionTag}'
            : 'Установлена актуальная версия.';
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _updateStatus = 'Не удалось проверить обновления: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isCheckingUpdate = false);
      }
    }
  }

  Future<void> _openExternalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return;
    }
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось открыть ссылку')),
      );
    }
  }

  Future<void> _fetchLiveRate({required bool showSnack}) async {
    if (_isFetchingRate) {
      return;
    }
    setState(() => _isFetchingRate = true);
    try {
      final response = await http.get(Uri.parse(_cbrUrl));
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final valute = data['Valute'] as Map<String, dynamic>;
      final cny = valute['CNY'] as Map<String, dynamic>;
      final value = (cny['Value'] as num).toDouble();
      final nominal = (cny['Nominal'] as num).toDouble();
      final rate = value / nominal;
      final date = (data['Date'] as String?) ?? '';
      setState(() {
        _liveRate = rate;
        _rateInfo = 'ЦБ РФ: ${date.split('T').first}';
      });
      _saveState();
      if (showSnack && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Курс обновлен: ${rate.toStringAsFixed(4)} ₽'),
          ),
        );
      }
    } catch (e) {
      if (showSnack && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось загрузить курс: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isFetchingRate = false);
      }
    }
  }

  Future<void> _parseGoofish() async {
    final rawInput = _goofishUrlCtrl.text.trim();
    if (rawInput.isEmpty) {
      setState(() => _parserStatus = 'Нужна ссылка на товар.');
      return;
    }

    final urls = _extractUrlsFromText(rawInput);
    if (urls.isEmpty) {
      setState(() => _parserStatus = 'В тексте не найдена ссылка.');
      return;
    }

    final pickedUrl = _pickBestUrl(urls);
    final baseUri = Uri.tryParse(pickedUrl);
    if (baseUri == null || !baseUri.hasScheme) {
      setState(() => _parserStatus = 'Ссылка некорректная.');
      return;
    }

    setState(() {
      _isParsing = true;
      _isTranslatingDescription = false;
      _isParserDetailsOpen = false;
      _parserStatus = 'Нормализую ссылку...';
    });

    try {
      final normalizedUri = await _normalizeSourceUri(baseUri);
      final response = await http.get(normalizedUri, headers: _browserHeaders);
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }

      final body = response.body;
      final document = html_parser.parse(body);
      final itemId = _extractItemIdFromText(
        '$rawInput ${normalizedUri.toString()} $body',
      );
      final canonicalUrl = itemId != null
          ? 'https://www.goofish.com/item?id=$itemId'
          : normalizedUri.toString();

      final title = _extractTitle(document, rawInput);
      final images = _extractImages(document);
      final imageUrl = images.isEmpty ? null : images.first;
      final price = _extractPrice(document, body);
      final descriptionZh = _extractDescriptionZh(document, body);

      final parsed = ParsedItem(
        title: title,
        imageUrl: imageUrl,
        images: images,
        priceCny: price,
        sourceUrl: canonicalUrl,
        descriptionZh: descriptionZh,
        descriptionRu: null,
      );

      setState(() {
        _goofishUrlCtrl.text = normalizedUri.toString();
        _parsedItem = parsed;
        _parserStatus = price == null
            ? 'Карточка найдена: ${images.length} фото, цена не извлечена.'
            : 'Карточка распознана: ${images.length} фото, цена ${_formatNumber(price)} ¥.';
      });
      _saveState();

      if (descriptionZh != null && descriptionZh.isNotEmpty) {
        setState(() => _isTranslatingDescription = true);
        final descriptionRu = await _maybeTranslateZhToRu(descriptionZh);
        if (!mounted) {
          return;
        }
        setState(() {
          _isTranslatingDescription = false;
          _parsedItem = ParsedItem(
            title: parsed.title,
            sourceUrl: parsed.sourceUrl,
            priceCny: parsed.priceCny,
            imageUrl: parsed.imageUrl,
            images: parsed.images,
            descriptionZh: parsed.descriptionZh,
            descriptionRu: descriptionRu,
          );
        });
        _saveState();
      }
    } catch (e) {
      setState(() {
        _isTranslatingDescription = false;
        _parserStatus = 'Ошибка парсинга: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isParsing = false);
      }
    }
  }

  List<String> _extractUrlsFromText(String input) {
    return _urlPattern
        .allMatches(input)
        .map(
          (m) => (m.group(0) ?? '')
              .replaceAll('&amp;', '&')
              .replaceFirst(RegExp(r'[，。！？、\)\]】」]+$'), ''),
        )
        .where((e) => e.isNotEmpty)
        .toList();
  }

  String _pickBestUrl(List<String> urls) {
    for (final url in urls) {
      final uri = Uri.tryParse(url);
      if (uri != null && uri.host.toLowerCase().contains('goofish.com')) {
        return url;
      }
    }
    return urls.first;
  }

  String? _extractItemIdFromText(String text) {
    final match = _itemIdPattern.firstMatch(text);
    return match?.namedGroup('id');
  }

  Future<Uri> _normalizeSourceUri(Uri rawUri) async {
    final host = rawUri.host.toLowerCase();
    if (host.contains('goofish.com')) {
      return rawUri;
    }

    if (!_isLikelyShortAlibabaHost(host)) {
      return rawUri;
    }

    try {
      final response = await http.get(rawUri, headers: _browserHeaders);
      final redirected = response.request?.url ?? rawUri;
      if (redirected.host.toLowerCase().contains('goofish.com')) {
        return redirected;
      }

      final htmlLinks = _extractUrlsFromText(response.body);
      for (final htmlLink in htmlLinks) {
        if (htmlLink.contains('goofish.com')) {
          final parsed = Uri.tryParse(htmlLink);
          if (parsed != null) {
            return parsed;
          }
        }
      }

      final itemId = _extractItemIdFromText(response.body);
      if (itemId != null) {
        return Uri.parse('https://www.goofish.com/item?id=$itemId');
      }

      return redirected;
    } catch (_) {
      return rawUri;
    }
  }

  bool _isLikelyShortAlibabaHost(String host) {
    final normalized = host.toLowerCase();
    return normalized.contains('m.tb.cn') ||
        normalized.endsWith('tb.cn') ||
        normalized.contains('taobao.com');
  }

  String _extractTitle(dom.Document document, String rawInput) {
    final fromIntro = RegExp(r'「(?<title>[^」]{5,120})」').firstMatch(rawInput);
    final introTitle = fromIntro?.namedGroup('title');
    if (introTitle != null && introTitle.trim().isNotEmpty) {
      return introTitle.trim();
    }

    final ogTitle = document
        .querySelector('meta[property="og:title"]')
        ?.attributes['content'];
    if (ogTitle != null && ogTitle.trim().isNotEmpty) {
      return ogTitle.trim();
    }

    final domTitle = document.querySelector('title')?.text.trim();
    if (domTitle != null && domTitle.isNotEmpty) {
      return domTitle.replaceAll('闲鱼 - 闲不住？上闲鱼！', 'GooFish').trim();
    }
    return 'Товар GooFish';
  }

  List<String> _extractImages(dom.Document document) {
    final collected = <String>[];
    final selectors = <String>[
      '.item-main-window-list-item--gXUlMEkj img',
      '.carouselItem--jwFj0Jpa img',
      '.item-main-window-carousel--OJQgNH3d img',
      'img[class*="ant-image-img"]',
      'meta[property="og:image"]',
    ];

    for (final selector in selectors) {
      for (final node in document.querySelectorAll(selector)) {
        final raw = node.attributes['src'] ?? node.attributes['content'];
        if (raw == null || raw.trim().isEmpty) {
          continue;
        }
        final normalized = _normalizeImageUrl(raw.trim());
        if (!normalized.contains('img.alicdn.com') &&
            !normalized.contains('goofish.com') &&
            !normalized.contains('taobao')) {
          continue;
        }
        collected.add(normalized);
      }
    }

    final deduplicated = <String>[];
    for (final url in collected) {
      if (!deduplicated.contains(url)) {
        deduplicated.add(url);
      }
    }

    deduplicated.sort((a, b) {
      final aScore = a.contains('_790x') ? 0 : 1;
      final bScore = b.contains('_790x') ? 0 : 1;
      return aScore.compareTo(bScore);
    });
    return deduplicated;
  }

  String _summaryText(String text, {int maxChars = 170}) {
    final normalized = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.length <= maxChars) {
      return normalized;
    }
    return '${normalized.substring(0, maxChars)}...';
  }

  Future<void> _openParserDetails() async {
    final item = _parsedItem;
    if (item == null || _isParserDetailsOpen) {
      return;
    }
    _isParserDetailsOpen = true;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B1220),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.85,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            builder: (context, controller) {
              final description =
                  (item.descriptionRu ?? item.descriptionZh ?? '').trim();
              return ListView(
                controller: controller,
                padding: const EdgeInsets.all(14),
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Карточка товара',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Text(
                    item.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (item.priceCny != null)
                    Text(
                      '¥ ${_formatNumber(item.priceCny!)}',
                      style: const TextStyle(
                        color: Color(0xFF67E8F9),
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                      ),
                    ),
                  const SizedBox(height: 10),
                  if (item.images.isNotEmpty)
                    SizedBox(
                      height: 120,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: item.images.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              item.images[index],
                              width: 120,
                              height: 120,
                              fit: BoxFit.cover,
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (description.isNotEmpty)
                    Text(
                      description,
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(height: 1.45),
                    ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _openParsedSource,
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Открыть на GooFish'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
    _isParserDetailsOpen = false;
  }

  String? _extractPriceFromNodeText(String? text) {
    if (text == null) {
      return null;
    }
    final normalized = text.replaceAll(RegExp(r'[^0-9.,]'), '');
    return normalized.isEmpty ? null : normalized;
  }

  double? _extractPrice(dom.Document document, String body) {
    final valueNode = document.querySelector('.value--EyQBSInp');
    final valueText = _extractPriceFromNodeText(valueNode?.text);
    final valueNodeParsed = _toDouble(valueText);
    if (valueNodeParsed > 0) {
      return valueNodeParsed;
    }

    final selectors = <String>['.price--OEWLbcxC', '[class*="price--"]'];
    for (final selector in selectors) {
      final candidate = document.querySelector(selector);
      final raw = _extractPriceFromNodeText(candidate?.text);
      if (raw == null) {
        continue;
      }
      final parsed = _toDouble(raw);
      if (parsed > 0) {
        return parsed;
      }
    }

    final patterns = <RegExp>[
      RegExp(
        r'class="value--[^"]*".{0,300}?class="price--[^"]*">(?<value>\d+(?:\.\d+)?)<',
        dotAll: true,
      ),
      RegExp(r'class="price--[^"]*"\s*[^>]*>(?<value>\d+(?:\.\d+)?)<'),
      RegExp(r'"price"\s*:\s*"?(?<value>\d+(?:\.\d+)?)"?'),
      RegExp(r'"sellingPrice"\s*:\s*"?(?<value>\d+(?:\.\d+)?)"?'),
      RegExp(r'(?<value>\d+(?:\.\d+)?)\s*元'),
      RegExp(r'¥\s*(?<value>\d+(?:\.\d+)?)'),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(body);
      if (match == null) {
        continue;
      }
      final value = match.namedGroup('value');
      final parsed = _toDouble(value);
      if (parsed > 0) {
        return parsed;
      }
    }
    return null;
  }

  String _normalizeImageUrl(String url) {
    var normalized = url.trim();
    if (normalized.startsWith('//')) {
      normalized = 'https:$normalized';
    }
    normalized = normalized.split('?').first;
    normalized = normalized.replaceFirst(RegExp(r'_(?:\d+x\d+.*|Q\d+.*)$'), '');
    normalized = normalized.replaceFirst(RegExp(r'\.webp$'), '');
    if (url.startsWith('//')) {
      return normalized;
    }
    return normalized;
  }

  String? _extractDescriptionZh(dom.Document document, String body) {
    final selectors = <String>[
      '.desc--GaIUKUQY',
      '[class*="desc--"]',
      'meta[name="description"]',
    ];
    for (final selector in selectors) {
      final node = document.querySelector(selector);
      if (node == null) {
        continue;
      }
      final text = (node.attributes['content'] ?? node.text).trim();
      final normalized = text.replaceAll(RegExp(r'\s+'), ' ');
      if (normalized.isNotEmpty && _cjkPattern.hasMatch(normalized)) {
        return normalized;
      }
    }

    final regexMatch = RegExp(
      r'class="desc--[^"]*">\s*<span><span>(?<value>.*?)</span>',
      dotAll: true,
    ).firstMatch(body);
    final fallback = regexMatch?.namedGroup('value');
    if (fallback == null || fallback.trim().isEmpty) {
      return null;
    }
    return fallback
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('\n', ' ')
        .trim();
  }

  Future<String?> _maybeTranslateZhToRu(String input) async {
    final text = input.trim();
    if (text.isEmpty || !_cjkPattern.hasMatch(text)) {
      return null;
    }

    try {
      final uri = Uri.https('translate.googleapis.com', '/translate_a/single', {
        'client': 'gtx',
        'sl': 'zh-CN',
        'tl': 'ru',
        'dt': 't',
        'q': text.length > 1200 ? '${text.substring(0, 1200)}...' : text,
      });
      final response = await http.get(uri, headers: _browserHeaders);
      if (response.statusCode == 200) {
        final payload = jsonDecode(response.body);
        if (payload is List && payload.isNotEmpty && payload.first is List) {
          final chunks = <String>[];
          for (final row in payload.first as List) {
            if (row is List && row.isNotEmpty && row.first is String) {
              chunks.add((row.first as String).trim());
            }
          }
          final translated = chunks
              .join(' ')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
          if (translated.isNotEmpty) {
            return translated;
          }
        }
      }
    } catch (_) {}

    try {
      final uri =
          Uri.https('api.mymemory.translated.net', '/get', <String, String>{
            'q': text.length > 450 ? '${text.substring(0, 450)}...' : text,
            'langpair': 'zh-CN|ru-RU',
          });
      final response = await http.get(uri, headers: _browserHeaders);
      if (response.statusCode != 200) {
        return null;
      }
      final payload = jsonDecode(response.body);
      if (payload is! Map<String, dynamic>) {
        return null;
      }
      final responseData = payload['responseData'];
      if (responseData is! Map<String, dynamic>) {
        return null;
      }
      final translated = (responseData['translatedText'] as String?)?.trim();
      if (translated == null || translated.isEmpty) {
        return null;
      }
      return translated;
    } catch (_) {
      return null;
    }
  }

  void _applyParsedPrice() {
    final price = _parsedItem?.priceCny;
    if (price == null) {
      return;
    }
    setState(() => _itemPriceCnyCtrl.text = price.toStringAsFixed(2));
    _saveState();
  }

  void _applyParsedTitle() {
    final title = _parsedItem?.title;
    if (title == null || title.isEmpty) {
      return;
    }
    setState(() => _itemNameCtrl.text = title);
    _saveState();
  }

  Future<void> _openParsedSource() async {
    final source = _parsedItem?.sourceUrl;
    if (source == null || source.isEmpty) {
      return;
    }
    await _openExternalUrl(source);
  }

  void _applyPreset({
    required String insurancePercent,
    required String commissionCny,
    required String shippingPerKg,
    required String weightKg,
  }) {
    setState(() {
      _insuranceEnabled = true;
      _commissionEnabled = true;
      _shippingEnabled = true;
      _insurancePercentCtrl.text = insurancePercent;
      _commissionCnyCtrl.text = commissionCny;
      _shippingCnyPerKgCtrl.text = shippingPerKg;
      _weightKgCtrl.text = weightKg;
    });
    _saveState();
  }

  void _clearOrderInputs() {
    setState(() {
      _itemNameCtrl.text = '';
      _itemPriceCnyCtrl.text = '';
      _insurancePercentCtrl.text = '2';
      _commissionCnyCtrl.text = '250';
      _shippingCnyPerKgCtrl.text = '0';
      _weightKgCtrl.text = '1';
      _deliveryRubCtrl.text = '0';
      _otherRubCtrl.text = '0';
      _manualRateCtrl.text = '12';
      _insuranceEnabled = false;
      _commissionEnabled = true;
      _shippingEnabled = false;
      _useLiveRate = false;
    });
    _saveState();
  }

  void _calcPress(String token) {
    if (token == 'C') {
      setState(() {
        _calcExpression = '';
        _calcDisplay = '0';
      });
      _saveState();
      return;
    }

    if (token == 'DEL') {
      if (_calcExpression.isEmpty) {
        return;
      }
      setState(() {
        _calcExpression = _calcExpression.substring(
          0,
          _calcExpression.length - 1,
        );
        _calcDisplay = _calcExpression.isEmpty ? '0' : _calcExpression;
      });
      _saveState();
      return;
    }

    if (token == '=') {
      _evaluateExpression();
      return;
    }

    setState(() {
      _calcExpression += token;
      _calcDisplay = _calcExpression;
    });
    _saveState();
  }

  void _evaluateExpression() {
    if (_calcExpression.isEmpty) {
      return;
    }
    try {
      final input = _calcExpression.replaceAll('×', '*').replaceAll('÷', '/');
      final expression = ShuntingYardParser().parse(input);
      final result = RealEvaluator(ContextModel()).evaluate(expression);
      final resultText = _formatNumber(result.toDouble());
      setState(() {
        _calcHistory = <String>[
          '$_calcExpression = $resultText',
          ..._calcHistory,
        ].take(12).toList();
        _calcDisplay = resultText;
        _calcExpression = resultText;
      });
      _saveState();
    } catch (_) {
      setState(() => _calcDisplay = 'Ошибка');
    }
  }

  double _toDouble(String? text) {
    if (text == null) {
      return 0;
    }
    final normalized = text.replaceAll(' ', '').replaceAll(',', '.').trim();
    return double.tryParse(normalized) ?? 0;
  }

  String _formatNumber(double value) {
    if (value % 1 == 0) {
      return value.toInt().toString();
    }
    return value
        .toStringAsFixed(4)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  OrderResult _calculateOrder() {
    final itemPrice = _toDouble(_itemPriceCnyCtrl.text);
    final insurancePercent = _insuranceEnabled
        ? _toDouble(_insurancePercentCtrl.text)
        : 0.0;
    final insuranceCny = itemPrice * insurancePercent / 100;
    final commission = _commissionEnabled
        ? _toDouble(_commissionCnyCtrl.text)
        : 0.0;
    final shippingCny = _shippingEnabled
        ? _toDouble(_shippingCnyPerKgCtrl.text) * _toDouble(_weightKgCtrl.text)
        : 0.0;
    final cnySubtotal = itemPrice + insuranceCny + commission + shippingCny;
    final deliveryRub = _toDouble(_deliveryRubCtrl.text);
    final otherRub = _toDouble(_otherRubCtrl.text);
    final rate = _useLiveRate
        ? (_liveRate ?? _toDouble(_manualRateCtrl.text))
        : _toDouble(_manualRateCtrl.text);
    final convertedRub = cnySubtotal * rate;
    final totalRub = convertedRub + deliveryRub + otherRub;

    return OrderResult(
      itemPriceCny: itemPrice,
      insuranceCny: insuranceCny,
      commissionCny: commission,
      shippingCny: shippingCny,
      cnySubtotal: cnySubtotal,
      rate: rate,
      convertedRub: convertedRub,
      deliveryRub: deliveryRub,
      otherRub: otherRub,
      totalRub: totalRub,
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = _calculateOrder();
    final tabs = <Widget>[
      _buildOrderTab(result),
      _buildParserTab(),
      _buildCalculatorTab(),
      _buildSettingsTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Goofish Calc'),
            SizedBox(height: 2),
            Text(
              'Расчет, парсинг, калькулятор, обновления',
              style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
            ),
          ],
        ),
        toolbarHeight: 68,
        actions: _tabIndex == 0
            ? <Widget>[
                IconButton(
                  tooltip: 'Очистить форму',
                  onPressed: _clearOrderInputs,
                  icon: const Icon(Icons.restart_alt),
                ),
                const SizedBox(width: 4),
              ]
            : const <Widget>[],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            transitionBuilder: (child, animation) {
              final slide = Tween<Offset>(
                begin: const Offset(0.04, 0),
                end: Offset.zero,
              ).animate(animation);
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(position: slide, child: child),
              );
            },
            child: KeyedSubtree(
              key: ValueKey<int>(_tabIndex),
              child: tabs[_tabIndex],
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) {
          setState(() => _tabIndex = index);
          _saveState();
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.calculate_outlined),
            selectedIcon: Icon(Icons.calculate),
            label: 'Заказ',
          ),
          NavigationDestination(
            icon: Icon(Icons.link_outlined),
            selectedIcon: Icon(Icons.link),
            label: 'Парсер',
          ),
          NavigationDestination(
            icon: Icon(Icons.pin_outlined),
            selectedIcon: Icon(Icons.pin),
            label: 'Калькулятор',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Настройки',
          ),
        ],
      ),
    );
  }

  Widget _buildOrderTab(OrderResult result) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Итог к оплате',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  _rubFmt.format(result.totalRub),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _StatPill(
                        label: 'Сумма в CNY',
                        value: '${_formatNumber(result.cnySubtotal)} ¥',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatPill(
                        label: 'Курс',
                        value: '${result.rate.toStringAsFixed(4)} ₽/¥',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Финальная сумма уже учитывает комиссии, доставку и прочие расходы.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Быстрые пресеты',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    ActionChip(
                      label: const Text('Лайт'),
                      onPressed: () => _applyPreset(
                        insurancePercent: '1',
                        commissionCny: '180',
                        shippingPerKg: '28',
                        weightKg: '0.6',
                      ),
                    ),
                    ActionChip(
                      label: const Text('Стандарт'),
                      onPressed: () => _applyPreset(
                        insurancePercent: '2',
                        commissionCny: '250',
                        shippingPerKg: '35',
                        weightKg: '1',
                      ),
                    ),
                    ActionChip(
                      label: const Text('Тяжелый заказ'),
                      onPressed: () => _applyPreset(
                        insurancePercent: '2.5',
                        commissionCny: '320',
                        shippingPerKg: '40',
                        weightKg: '2.5',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Параметры товара',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                _InputField(
                  label: 'Название товара',
                  hint: 'Например: iPhone 14 Pro 256 GB',
                  controller: _itemNameCtrl,
                  icon: Icons.inventory_2_outlined,
                ),
                const SizedBox(height: 10),
                _InputField(
                  label: 'Цена товара',
                  hint: 'Цена в юанях',
                  controller: _itemPriceCnyCtrl,
                  suffix: '¥',
                  keyboardType: TextInputType.number,
                  icon: Icons.sell_outlined,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Дополнительные расходы в CNY',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                _SwitchRow(
                  title: 'Страховка (%)',
                  value: _insuranceEnabled,
                  onChanged: (v) {
                    setState(() => _insuranceEnabled = v);
                    _saveState();
                  },
                ),
                if (_insuranceEnabled) ...<Widget>[
                  const SizedBox(height: 8),
                  _InputField(
                    label: 'Процент страховки',
                    hint: 'Обычно 1-3%',
                    controller: _insurancePercentCtrl,
                    suffix: '%',
                    keyboardType: TextInputType.number,
                    icon: Icons.security_outlined,
                  ),
                ],
                const SizedBox(height: 8),
                _SwitchRow(
                  title: 'Комиссия посредника',
                  subtitle: 'По умолчанию 250 ¥',
                  value: _commissionEnabled,
                  onChanged: (v) {
                    setState(() => _commissionEnabled = v);
                    _saveState();
                  },
                ),
                if (_commissionEnabled) ...<Widget>[
                  const SizedBox(height: 8),
                  _InputField(
                    label: 'Комиссия',
                    hint: 'Фикс в юанях',
                    controller: _commissionCnyCtrl,
                    suffix: '¥',
                    keyboardType: TextInputType.number,
                    icon: Icons.account_balance_wallet_outlined,
                  ),
                ],
                const SizedBox(height: 8),
                _SwitchRow(
                  title: 'Стоимость по весу',
                  value: _shippingEnabled,
                  onChanged: (v) {
                    setState(() => _shippingEnabled = v);
                    _saveState();
                  },
                ),
                if (_shippingEnabled) ...<Widget>[
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _InputField(
                          label: '¥ за кг',
                          hint: 'Тариф перевозки',
                          controller: _shippingCnyPerKgCtrl,
                          keyboardType: TextInputType.number,
                          icon: Icons.local_shipping_outlined,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _InputField(
                          label: 'Вес (кг)',
                          hint: 'Вес посылки',
                          controller: _weightKgCtrl,
                          keyboardType: TextInputType.number,
                          icon: Icons.scale_outlined,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Курс и локальные расходы',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: SegmentedButton<bool>(
                        segments: const <ButtonSegment<bool>>[
                          ButtonSegment<bool>(
                            value: false,
                            label: Text('Ручной'),
                            icon: Icon(Icons.tune),
                          ),
                          ButtonSegment<bool>(
                            value: true,
                            label: Text('Актуальный'),
                            icon: Icon(Icons.sync),
                          ),
                        ],
                        selected: <bool>{_useLiveRate},
                        onSelectionChanged: (selection) {
                          final next = selection.first;
                          setState(() => _useLiveRate = next);
                          if (next) {
                            unawaited(_fetchLiveRate(showSnack: true));
                          }
                          _saveState();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Обновить курс',
                      onPressed: _isFetchingRate
                          ? null
                          : () => _fetchLiveRate(showSnack: true),
                      icon: _isFetchingRate
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _InputField(
                  label: 'Курс CNY → RUB',
                  hint: 'Сколько рублей за 1 юань',
                  controller: _manualRateCtrl,
                  suffix: '₽',
                  enabled: !_useLiveRate,
                  keyboardType: TextInputType.number,
                  icon: Icons.currency_exchange,
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _useLiveRate
                        ? 'Источник: $_rateInfo. Текущий: ${(_liveRate ?? 0).toStringAsFixed(4)}'
                        : 'Используется ручной курс.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _InputField(
                  label: 'Доставка по РФ',
                  hint: 'Локальная доставка',
                  controller: _deliveryRubCtrl,
                  suffix: '₽',
                  keyboardType: TextInputType.number,
                  icon: Icons.home_outlined,
                ),
                const SizedBox(height: 8),
                _InputField(
                  label: 'Прочие расходы',
                  hint: 'Упаковка, комиссия банка',
                  controller: _otherRubCtrl,
                  suffix: '₽',
                  keyboardType: TextInputType.number,
                  icon: Icons.receipt_long_outlined,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Детализация',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _line('Товар', '${_formatNumber(result.itemPriceCny)} ¥'),
                _line('Страховка', '${_formatNumber(result.insuranceCny)} ¥'),
                _line('Комиссия', '${_formatNumber(result.commissionCny)} ¥'),
                _line(
                  'Весовая доставка',
                  '${_formatNumber(result.shippingCny)} ¥',
                ),
                _line('Сумма в CNY', '${_formatNumber(result.cnySubtotal)} ¥'),
                _line('Перевод в RUB', _rubFmt.format(result.convertedRub)),
                _line('Доставка по РФ', _rubFmt.format(result.deliveryRub)),
                _line('Прочее', _rubFmt.format(result.otherRub)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildParserTab() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Парсер карточки GooFish',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                _InputField(
                  label: 'Ссылка на GooFish',
                  hint: 'Можно вставлять весь текст из мессенджера с m.tb.cn',
                  controller: _goofishUrlCtrl,
                  keyboardType: TextInputType.multiline,
                  icon: Icons.link,
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _isParsing ? null : _parseGoofish,
                        icon: _isParsing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.travel_explore),
                        label: Text(_isParsing ? 'Парсинг...' : 'Парсить'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Очистить ссылку',
                      onPressed: () {
                        setState(() {
                          _goofishUrlCtrl.clear();
                          _parsedItem = null;
                          _parserStatus =
                              'Вставьте ссылку и нажмите "Парсить".';
                        });
                        _saveState();
                      },
                      icon: const Icon(Icons.clear),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _parserStatus,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: _parsedItem == null
              ? const SizedBox.shrink()
              : Card(
                  key: ValueKey<String>(_parsedItem!.sourceUrl),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Container(
                              width: 88,
                              height: 88,
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F172A),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFF1F2937),
                                ),
                              ),
                              child: _parsedItem!.imageUrl == null
                                  ? const Icon(
                                      Icons.image_not_supported_outlined,
                                    )
                                  : Image.network(
                                      _parsedItem!.imageUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const Icon(
                                        Icons.broken_image_outlined,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    _parsedItem!.title,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _parsedItem!.priceCny == null
                                        ? 'Цена не извлечена'
                                        : 'Цена: ${_formatNumber(_parsedItem!.priceCny!)} ¥',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF67E8F9),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (_parsedItem!.descriptionZh != null &&
                            _parsedItem!.descriptionZh!.isNotEmpty)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F172A),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFF1F2937),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Описание (перевод)',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                const SizedBox(height: 6),
                                if (_isTranslatingDescription)
                                  const Row(
                                    children: <Widget>[
                                      SizedBox(
                                        height: 14,
                                        width: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                      SizedBox(width: 8),
                                      Text('Перевожу с китайского...'),
                                    ],
                                  )
                                else
                                  Text(
                                    _summaryText(
                                      (_parsedItem!.descriptionRu ??
                                              _parsedItem!.descriptionZh ??
                                              '')
                                          .replaceAll('\n', ' '),
                                      maxChars: 170,
                                    ),
                                    maxLines: 4,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: const Color(0xFFCBD5E1),
                                          height: 1.4,
                                        ),
                                  ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _applyParsedTitle,
                                icon: const Icon(Icons.title),
                                label: const Text('В название'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _parsedItem!.priceCny == null
                                    ? null
                                    : _applyParsedPrice,
                                icon: const Icon(Icons.input),
                                label: const Text('В цену'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: () {
                                  _applyParsedTitle();
                                  _applyParsedPrice();
                                },
                                icon: const Icon(Icons.bolt),
                                label: const Text('Применить все'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _openParsedSource,
                                icon: const Icon(Icons.open_in_new),
                                label: const Text('Открыть'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _openParserDetails,
                                icon: const Icon(Icons.open_in_full),
                                label: const Text('Подробнее'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildSettingsTab() {
    final release = _releaseInfo;
    final releaseTitle = release == null
        ? 'Последний релиз: неизвестно'
        : 'Последний релиз: ${release.versionTag}';

    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Обновления приложения',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _line('Текущая версия', _appVersion),
                _line('Источник', 'GitHub Releases'),
                _line('Репозиторий', 'zxzum/Goofish-Calculator'),
                const SizedBox(height: 8),
                Text(
                  releaseTitle,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  _updateStatus,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _isCheckingUpdate ? null : _checkUpdates,
                        icon: _isCheckingUpdate
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.system_update_alt),
                        label: const Text('Проверить обновления'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _openExternalUrl(
                          release?.htmlUrl.isNotEmpty == true
                              ? release!.htmlUrl
                              : _releasesPageUrl,
                        ),
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('Открыть Releases'),
                      ),
                    ),
                    if (release?.apkUrl != null) ...<Widget>[
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () => _openExternalUrl(release!.apkUrl!),
                          icon: const Icon(Icons.download),
                          label: const Text('Скачать APK'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        if (release != null && release.notes.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Что нового',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _summaryText(release.notes, maxChars: 500),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFFCBD5E1),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCalculatorTab() {
    const buttons = <String>[
      'C',
      '(',
      ')',
      'DEL',
      '7',
      '8',
      '9',
      '÷',
      '4',
      '5',
      '6',
      '×',
      '1',
      '2',
      '3',
      '-',
      '0',
      '.',
      '=',
      '+',
    ];

    return Column(
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  _calcDisplay,
                  textAlign: TextAlign.right,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  _calcExpression,
                  textAlign: TextAlign.right,
                  style: Theme.of(context).textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: GridView.builder(
            itemCount: buttons.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.2,
            ),
            itemBuilder: (context, index) {
              final token = buttons[index];
              final isAccent = <String>{
                '+',
                '-',
                '×',
                '÷',
                '=',
                'C',
                'DEL',
              }.contains(token);
              return FilledButton.tonal(
                style: FilledButton.styleFrom(
                  backgroundColor: isAccent
                      ? const Color(0xFF123040)
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => _calcPress(token),
                child: Text(
                  token,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              );
            },
          ),
        ),
        if (_calcHistory.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          SizedBox(
            height: 120,
            child: Card(
              child: ListView.separated(
                padding: const EdgeInsets.all(10),
                itemCount: _calcHistory.length,
                itemBuilder: (context, index) => Text(_calcHistory[index]),
                separatorBuilder: (_, _) => const Divider(height: 8),
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
      ],
    );
  }

  Widget _line(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF1F2937)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: const Color(0xFF94A3B8)),
          ),
          const SizedBox(height: 3),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  const _InputField({
    required this.label,
    required this.controller,
    required this.icon,
    this.enabled = true,
    this.hint,
    this.suffix,
    this.keyboardType,
  });

  final String label;
  final TextEditingController controller;
  final IconData icon;
  final bool enabled;
  final String? hint;
  final String? suffix;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        suffixText: suffix,
        isDense: true,
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF1F2937)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class ParsedItem {
  const ParsedItem({
    required this.title,
    required this.sourceUrl,
    this.priceCny,
    this.imageUrl,
    this.images = const <String>[],
    this.descriptionZh,
    this.descriptionRu,
  });

  final String title;
  final String sourceUrl;
  final double? priceCny;
  final String? imageUrl;
  final List<String> images;
  final String? descriptionZh;
  final String? descriptionRu;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'title': title,
    'sourceUrl': sourceUrl,
    'priceCny': priceCny,
    'imageUrl': imageUrl,
    'images': images,
    'descriptionZh': descriptionZh,
    'descriptionRu': descriptionRu,
  };

  factory ParsedItem.fromJson(Map<String, dynamic> json) {
    return ParsedItem(
      title: (json['title'] as String?) ?? 'Товар GooFish',
      sourceUrl: (json['sourceUrl'] as String?) ?? '',
      priceCny: (json['priceCny'] as num?)?.toDouble(),
      imageUrl: json['imageUrl'] as String?,
      images:
          (json['images'] as List<dynamic>?)?.map((e) => '$e').toList() ??
          const <String>[],
      descriptionZh: json['descriptionZh'] as String?,
      descriptionRu: json['descriptionRu'] as String?,
    );
  }
}

class ReleaseInfo {
  const ReleaseInfo({
    required this.versionTag,
    required this.htmlUrl,
    required this.notes,
    required this.publishedAt,
    this.apkUrl,
  });

  final String versionTag;
  final String htmlUrl;
  final String notes;
  final String publishedAt;
  final String? apkUrl;

  factory ReleaseInfo.fromGithub(Map<String, dynamic> json) {
    final assets = (json['assets'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .toList();

    String? chooseApk(List<Map<String, dynamic>> list) {
      for (final asset in list) {
        final name = (asset['name'] as String? ?? '').toLowerCase();
        final url = asset['browser_download_url'] as String?;
        if (url == null || url.isEmpty) {
          continue;
        }
        if (name.endsWith('.apk') && name.contains('arm64')) {
          return url;
        }
      }
      for (final asset in list) {
        final name = (asset['name'] as String? ?? '').toLowerCase();
        final url = asset['browser_download_url'] as String?;
        if (url == null || url.isEmpty) {
          continue;
        }
        if (name.endsWith('.apk')) {
          return url;
        }
      }
      return null;
    }

    return ReleaseInfo(
      versionTag:
          (json['tag_name'] as String?) ??
          (json['name'] as String?) ??
          'unknown',
      htmlUrl: (json['html_url'] as String?) ?? '',
      notes: (json['body'] as String?) ?? '',
      publishedAt: (json['published_at'] as String?) ?? '',
      apkUrl: chooseApk(assets),
    );
  }
}

class OrderResult {
  const OrderResult({
    required this.itemPriceCny,
    required this.insuranceCny,
    required this.commissionCny,
    required this.shippingCny,
    required this.cnySubtotal,
    required this.rate,
    required this.convertedRub,
    required this.deliveryRub,
    required this.otherRub,
    required this.totalRub,
  });

  final double itemPriceCny;
  final double insuranceCny;
  final double commissionCny;
  final double shippingCny;
  final double cnySubtotal;
  final double rate;
  final double convertedRub;
  final double deliveryRub;
  final double otherRub;
  final double totalRub;
}
