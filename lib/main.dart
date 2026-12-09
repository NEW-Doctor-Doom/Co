import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:file_picker/file_picker.dart';

void main() => runApp(const T2SApp());

class T2SApp extends StatelessWidget {
  const T2SApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'T2S',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true).copyWith(
          colorScheme: const ColorScheme.dark(primary: Colors.greenAccent),
        ),
        home: const Home(),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final tts = FlutterTts();
  final ctrl = TextEditingController();

  List<String> engines = [];
  List<String> languages = [];
  List<Map<String, String>> voices = [];
  String? engine, lang;
  Map<String, String>? voice;
  double rate = 0.5, pitch = 1.0;
  bool playing = false, stopFlag = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await tts.awaitSpeakCompletion(true);
    final e = await tts.getEngines;
    engines = (e as List).map((x) => x.toString()).toList();
    engine = (await tts.getDefaultEngine)?.toString();
    await _loadLangsAndVoices();
    if (languages.contains('hi-IN')) await _setLang('hi-IN');
    setState(() {});
  }

  Future<void> _loadLangsAndVoices() async {
    languages = ((await tts.getLanguages) as List).map((x) => x.toString()).toList()
      ..sort();
    voices = ((await tts.getVoices) as List)
        .map((v) => Map<String, String>.from(
            (v as Map).map((k, val) => MapEntry(k.toString(), val.toString()))))
        .toList();
  }

  Future<void> _setEngine(String e) async {
    await tts.setEngine(e);
    engine = e;
    lang = null;
    voice = null;
    await _loadLangsAndVoices();
    setState(() {});
  }

  Future<void> _setLang(String l) async {
    lang = l;
    await tts.setLanguage(l);
    final list = voices.where((v) => v['locale'] == l).toList();
    voice = list.isNotEmpty ? list.first : null;
    if (voice != null) await tts.setVoice(voice!);
    setState(() {});
  }

  Future<void> _setVoice(Map<String, String> v) async {
    voice = v;
    await tts.setVoice({'name': v['name']!, 'locale': v['locale']!});
    setState(() {});
  }

  // Android ek baar me ~4000 chars hi bolta hai, isliye chunks me todte hain
  List<String> _chunks(String text) {
    final out = <String>[];
    for (final para in text.split(RegExp(r'\n+'))) {
      var p = para.trim();
      while (p.length > 3000) {
        var cut = p.lastIndexOf(RegExp(r'[।.!?]'), 3000);
        if (cut < 500) cut = 3000;
        out.add(p.substring(0, cut + 1));
        p = p.substring(cut + 1).trim();
      }
      if (p.isNotEmpty) out.add(p);
    }
    return out;
  }

  Future<void> _play() async {
    if (playing) return _stop();
    final sel = ctrl.selection;
    final text = (sel.isValid && !sel.isCollapsed)
        ? sel.textInside(ctrl.text)
        : (sel.isValid ? ctrl.text.substring(sel.start) : ctrl.text);
    if (text.trim().isEmpty) return;
    await tts.setSpeechRate(rate);
    await tts.setPitch(pitch);
    stopFlag = false;
    setState(() => playing = true);
    for (final c in _chunks(text)) {
      if (stopFlag) break;
      await tts.speak(c);
    }
    if (mounted) setState(() => playing = false);
  }

  Future<void> _stop() async {
    stopFlag = true;
    await tts.stop();
    setState(() => playing = false);
  }

  Future<void> _openFile() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.any);
    if (r?.files.single.path == null) return;
    ctrl.text = await File(r!.files.single.path!).readAsString();
  }

  void _settings() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(builder: (ctx, set) {
        void both(VoidCallback f) {
          f();
          set(() {});
          setState(() {});
        }

        final langVoices = voices.where((v) => v['locale'] == lang).toList();
        return Padding(
          padding: const EdgeInsets.all(16),
          child: ListView(shrinkWrap: true, children: [
            const Text('Speech engine', style: TextStyle(color: Colors.greenAccent)),
            DropdownButton<String>(
              isExpanded: true,
              value: engines.contains(engine) ? engine : null,
              items: engines.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
              onChanged: (e) async {
                await _setEngine(e!);
                set(() {});
              },
            ),
            const Text('Speech voice', style: TextStyle(color: Colors.greenAccent)),
            DropdownButton<String>(
              isExpanded: true,
              value: languages.contains(lang) ? lang : null,
              hint: const Text('Language'),
              items: languages.map((l) => DropdownMenuItem(value: l, child: Text(l))).toList(),
              onChanged: (l) async {
                await _setLang(l!);
                set(() {});
              },
            ),
            DropdownButton<Map<String, String>>(
              isExpanded: true,
              value: langVoices.contains(voice) ? voice : null,
              hint: const Text('Voice'),
              items: langVoices
                  .map((v) => DropdownMenuItem(value: v, child: Text(v['name'] ?? '')))
                  .toList(),
              onChanged: (v) async {
                await _setVoice(v!);
                set(() {});
              },
            ),
            const Text('Speech rate', style: TextStyle(color: Colors.greenAccent)),
            Slider(value: rate, min: 0.1, max: 1.0, onChanged: (v) => both(() => rate = v)),
            const Text('Speech pitch', style: TextStyle(color: Colors.greenAccent)),
            Slider(value: pitch, min: 0.5, max: 2.0, onChanged: (v) => both(() => pitch = v)),
          ]),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('T2S'),
          actions: [
            IconButton(icon: const Icon(Icons.folder_open), onPressed: _openFile),
            IconButton(icon: const Icon(Icons.delete), onPressed: () => ctrl.clear()),
            IconButton(icon: const Icon(Icons.settings), onPressed: _settings),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: ctrl,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            decoration: const InputDecoration(border: InputBorder.none, hintText: 'Text yahan likho ya paste karo'),
          ),
        ),
        floatingActionButton: FloatingActionButton.large(
          backgroundColor: Colors.green,
          onPressed: _play,
          child: Icon(playing ? Icons.stop : Icons.play_arrow, size: 48),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      );
}
