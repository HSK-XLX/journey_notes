import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'cities.dart';
import 'travel_store.dart';

const ink = Color(0xFF17201E);
const green = Color(0xFF41634D);
const mint = Color(0xFFDBE9D4);
const paper = Color(0xFFF7F7F1);
const galleryChannel = MethodChannel('journey_notes/media_export');
DateTime? lastNominatimRequest;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const JourneyNotesApp());
}

class JourneyNotesApp extends StatelessWidget {
  const JourneyNotesApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '同行 · 旅行记录',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: paper,
          colorScheme: ColorScheme.fromSeed(seedColor: green, surface: paper),
          fontFamily: 'sans-serif',
          appBarTheme: const AppBarTheme(backgroundColor: paper, foregroundColor: ink, centerTitle: false),
          navigationBarTheme: NavigationBarThemeData(
            backgroundColor: paper,
            indicatorColor: mint,
            labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          ),
        ),
        home: const HomeShell(),
      );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int selectedTab = 0;
  final mapController = MapController();
  List<TravelMemory> memories = [];

  @override
  void initState() {
    super.initState();
    refreshMemories();
  }

  Future<void> refreshMemories() async {
    final result = await TravelStore.instance.memories();
    if (mounted) setState(() => memories = result);
  }

  Future<void> chooseCity(TravelCity city) async {
    setState(() => selectedTab = 0);
    mapController.move(city.point, 10.5);
    final id = await TravelStore.instance.createTrip(
      id: const Uuid().v4(), city: city.name, province: city.province,
      latitude: city.point.latitude, longitude: city.point.longitude,
    );
    await refreshMemories();
    if (!mounted) return;
    final memory = memories.firstWhere((item) => item.id == id);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TripPage(memory: memory)));
    refreshMemories();
  }

  Future<void> openSearch() async {
    final city = await showModalBottomSheet<TravelCity>(
      context: context, isScrollControlled: true, backgroundColor: paper,
      builder: (_) => const CitySearchSheet(),
    );
    if (city != null) chooseCity(city);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(child: selectedTab == 0 ? buildHome() : ProfilePage(memories: memories, onChanged: refreshMemories)),
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedTab,
          onDestinationSelected: (index) => setState(() => selectedTab = index),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: '地图'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: '我的'),
          ],
        ),
      );

  Widget buildHome() => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
          child: Row(children: [
            Container(width: 38, height: 38, decoration: BoxDecoration(color: mint, borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.explore, color: green)),
            const SizedBox(width: 10),
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('同行', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink)), Text('把一起去过的地方，慢慢记下来', style: TextStyle(fontSize: 10, color: Colors.black54))])),
            IconButton(onPressed: openSearch, icon: const Icon(Icons.search, color: ink), tooltip: '搜索城市'),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: InkWell(
            onTap: openSearch, borderRadius: BorderRadius.circular(16),
            child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE5E8DF))), child: const Row(children: [Icon(Icons.search, size: 19, color: green), SizedBox(width: 9), Text('搜索想记录的城市', style: TextStyle(fontSize: 12, color: Colors.black45)), Spacer(), Icon(Icons.keyboard_arrow_right, size: 18, color: Colors.black38)])),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          flex: 6,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: FlutterMap(
                mapController: mapController,
                options: MapOptions(initialCenter: const LatLng(35.8, 104.2), initialZoom: 3.8, minZoom: 3, maxZoom: 17, onTap: (_, point) => openCityAt(point)),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.journey.notes',
                    maxNativeZoom: 19,
                  ),
                  MarkerLayer(markers: memories.map((memory) {
                    return Marker(point: LatLng(memory.latitude, memory.longitude), width: 82, height: 38, child: GestureDetector(onTap: () => openMemory(memory), child: Column(children: [Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: green, borderRadius: BorderRadius.circular(8), boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 5)]), child: Text(memory.cityName, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700))), const Icon(Icons.location_on, color: green, size: 18)])));
                  }).toList()),
                  const RichAttributionWidget(attributions: [TextSourceAttribution('© OpenStreetMap contributors')]),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 13, 18, 8),
          child: Row(children: [const Expanded(child: Text('最近的城市记录', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: ink))), Text('${memories.length} 个城市', style: const TextStyle(fontSize: 10, color: Colors.black45))]),
        ),
        Expanded(flex: 3, child: memories.isEmpty ? emptyHistory() : ListView.separated(padding: const EdgeInsets.fromLTRB(14, 4, 14, 8), itemCount: memories.take(5).length, separatorBuilder: (_, __) => const SizedBox(height: 6), itemBuilder: (_, index) => MemoryTile(memory: memories[index], onTap: () => openMemory(memories[index])))),
      ]);

  Widget emptyHistory() => Center(child: Padding(padding: const EdgeInsets.only(bottom: 18), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.photo_album_outlined, size: 30, color: green), const SizedBox(height: 7), const Text('从一座城市开始记录', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)), const SizedBox(height: 3), TextButton(onPressed: openSearch, child: const Text('选择城市'))])));

  Future<void> openCityAt(LatLng point) async {
    final nearest = chinaCities.reduce((a, b) => const Distance().as(LengthUnit.Kilometer, point, a.point) < const Distance().as(LengthUnit.Kilometer, point, b.point) ? a : b);
    final distance = const Distance().as(LengthUnit.Kilometer, point, nearest.point);
    if (distance > 90) { openSearch(); return; }
    chooseCity(nearest);
  }

  Future<void> openMemory(TravelMemory memory) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TripPage(memory: memory)));
    refreshMemories();
  }
}

class CitySearchSheet extends StatefulWidget {
  const CitySearchSheet({super.key});
  @override
  State<CitySearchSheet> createState() => _CitySearchSheetState();
}

class _CitySearchSheetState extends State<CitySearchSheet> {
  final controller = TextEditingController();
  List<TravelCity> results = chinaCities.take(12).toList();
  bool searchingOnline = false;
  String? searchMessage;

  @override
  void dispose() { controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.viewInsetsOf(context).bottom + 22),
        child: SizedBox(height: 480, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('选择一座城市', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 13),
          TextField(controller: controller, autofocus: true, onSubmitted: (_) => searchOnline(), onChanged: (value) => setState(() { results = value.trim().isEmpty ? chinaCities.take(12).toList() : searchCities(value); searchMessage = null; }), decoration: InputDecoration(hintText: '输入城市名称', prefixIcon: const Icon(Icons.search), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
          Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: searchingOnline ? null : searchOnline, icon: searchingOnline ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.public, size: 15), label: Text(searchingOnline ? '正在搜索…' : '在线搜索更多城市'))),
          if (searchMessage != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(searchMessage!, style: const TextStyle(fontSize: 9, color: Colors.black54))),
          const SizedBox(height: 10),
          Expanded(child: results.isEmpty ? const Center(child: Text('没有找到匹配城市', style: TextStyle(color: Colors.black54))) : ListView.separated(itemCount: results.length, separatorBuilder: (_, __) => const Divider(height: 1), itemBuilder: (_, index) { final city = results[index]; return ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.location_city, color: green), title: Text(city.name, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(city.province), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.pop(context, city)); })),
          const Text('在线搜索会将城市名称发送至 OpenStreetMap；记录和媒体仍只保存在本机。', style: TextStyle(fontSize: 8, color: Colors.black45)),
        ])),
      );

  Future<void> searchOnline() async {
    final query = controller.text.trim();
    if (query.isEmpty) return;
    setState(() { searchingOnline = true; searchMessage = null; });
    try {
      final previousRequest = lastNominatimRequest;
      if (previousRequest != null) {
        final wait = const Duration(seconds: 1) - DateTime.now().difference(previousRequest);
        if (wait > Duration.zero) await Future<void>.delayed(wait);
      }
      lastNominatimRequest = DateTime.now();
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'city': query,
        'country': 'China',
        'format': 'jsonv2',
        'addressdetails': '1',
        'limit': '8',
        'accept-language': 'zh-CN',
      });
      final response = await http.get(uri, headers: const {'User-Agent': 'JourneyNotes/1.0'}).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw const HttpException('城市服务暂时不可用');
      final rows = jsonDecode(response.body) as List<dynamic>;
      final found = <TravelCity>[];
      for (final value in rows) {
        final row = value as Map<String, dynamic>;
        final address = row['address'] as Map<String, dynamic>? ?? const {};
        final name = (address['city'] ?? address['town'] ?? address['municipality'] ?? address['county'] ?? row['name'])?.toString();
        final province = (address['state'] ?? address['province'] ?? '中国').toString();
        final latitude = double.tryParse(row['lat']?.toString() ?? '');
        final longitude = double.tryParse(row['lon']?.toString() ?? '');
        if (name == null || name.isEmpty || latitude == null || longitude == null) continue;
        if (latitude < 17 || latitude > 54 || longitude < 73 || longitude > 135) continue;
        found.add(TravelCity(name, province, LatLng(latitude, longitude)));
      }
      if (!mounted) return;
      setState(() {
        results = found;
        searchMessage = found.isEmpty ? '没有找到结果，可试试本地城市列表。' : '在线搜索结果';
      });
    } catch (_) {
      if (mounted) setState(() => searchMessage = '在线搜索失败，请检查网络或从本地城市中选择。');
    } finally {
      if (mounted) setState(() => searchingOnline = false);
    }
  }
}

class MemoryTile extends StatelessWidget {
  const MemoryTile({super.key, required this.memory, required this.onTap});
  final TravelMemory memory;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(color: Colors.white, borderRadius: BorderRadius.circular(14), child: InkWell(borderRadius: BorderRadius.circular(14), onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), child: Row(children: [Container(width: 34, height: 34, decoration: BoxDecoration(color: mint, borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.place, color: green, size: 18)), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${memory.province} · ${memory.cityName}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)), Text('${memory.startedAt.year}.${memory.startedAt.month.toString().padLeft(2, '0')}.${memory.startedAt.day.toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 9, color: Colors.black45))])), Text('${memory.mediaCount} 项', style: const TextStyle(fontSize: 9, color: Colors.black54)), const SizedBox(width: 4), const Icon(Icons.chevron_right, size: 17, color: Colors.black38)]))));
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.memories, required this.onChanged});
  final List<TravelMemory> memories;
  final Future<void> Function() onChanged;
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final qqController = TextEditingController();
  bool saved = false;

  @override
  void initState() { super.initState(); SharedPreferences.getInstance().then((prefs) { if (mounted) qqController.text = prefs.getString('qq_number') ?? ''; }); }
  @override
  void dispose() { qqController.dispose(); super.dispose(); }

  Future<void> saveQQ() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('qq_number', qqController.text.trim());
    setState(() => saved = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => saved = false);
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(18, 22, 18, 30), children: [
        const Text('个人配置', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: ink)),
        const SizedBox(height: 5), const Text('旅行记忆只保存在这台设备', style: TextStyle(fontSize: 11, color: Colors.black54)),
        const SizedBox(height: 20),
        Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('QQ 空间相册', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 5), const Text('保存 QQ 号方便识别账号。照片不会自动上传，导出到手机相册后，你可以在 QQ 空间选择城市相册并确认上传。', style: TextStyle(fontSize: 10, height: 1.6, color: Colors.black54)),
          const SizedBox(height: 13),
          Row(children: [Expanded(child: TextField(controller: qqController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: '我的 QQ 号', prefixIcon: const Icon(Icons.alternate_email), filled: true, fillColor: paper, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)))), const SizedBox(width: 8), FilledButton(onPressed: saveQQ, child: Text(saved ? '已保存' : '保存'))]),
        ])),
        const SizedBox(height: 20),
        Row(children: [const Expanded(child: Text('记录过的城市', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800))), Text('${widget.memories.length}', style: const TextStyle(fontSize: 11, color: green))]),
        const SizedBox(height: 8),
        if (widget.memories.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 28), child: Center(child: Text('还没有旅行记录', style: TextStyle(color: Colors.black45, fontSize: 11)))) else ...widget.memories.map((memory) => Padding(padding: const EdgeInsets.only(bottom: 7), child: MemoryTile(memory: memory, onTap: () async { await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TripPage(memory: memory))); widget.onChanged(); }))),
        const SizedBox(height: 14), const Text('本地数据说明', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
        const SizedBox(height: 5), const Text('照片、视频和旅行索引保存在 APP 私有目录。卸载 APP 或清除应用数据会删除这些本地内容。建议定期导出到 QQ 空间或其他位置。', style: TextStyle(fontSize: 10, height: 1.6, color: Colors.black54)),
      ]);
}

class TripPage extends StatefulWidget {
  const TripPage({super.key, required this.memory});
  final TravelMemory memory;
  @override
  State<TripPage> createState() => _TripPageState();
}

class _TripPageState extends State<TripPage> {
  List<TravelMedia> media = [];
  bool busy = false;

  @override
  void initState() { super.initState(); refresh(); }
  Future<void> refresh() async { final result = await TravelStore.instance.mediaFor(widget.memory.id); if (mounted) setState(() => media = result); }

  Future<void> importMedia() async {
    final selection = await FilePicker.platform.pickFiles(type: FileType.media, allowMultiple: true, dialogTitle: '选择照片或视频');
    if (selection == null) return;
    setState(() => busy = true);
    try {
      final docs = await getApplicationDocumentsDirectory();
      final directory = Directory(p.join(docs.path, 'journeys', widget.memory.id));
      await directory.create(recursive: true);
      for (final picked in selection.files) {
        final sourcePath = picked.path;
        if (sourcePath == null) continue;
        final extension = p.extension(picked.name).toLowerCase();
        final id = const Uuid().v4();
        final destination = p.join(directory.path, '$id$extension');
        await File(sourcePath).copy(destination);
        final kind = const {'.mp4', '.mov', '.m4v', '.3gp', '.webm'}.contains(extension) ? 'video' : 'image';
        try {
          await TravelStore.instance.addMedia(TravelMedia(id: id, tripId: widget.memory.id, path: destination, name: picked.name, kind: kind, createdAt: DateTime.now()));
        } catch (_) {
          await File(destination).delete();
          rethrow;
        }
      }
      await refresh();
      if (mounted) showMessage('已保存到本机');
    } catch (error) {
      if (mounted) showMessage('导入失败：$error');
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> exportToQQ() async {
    final pending = media.where((item) => item.exportedAt == null).toList();
    if (pending.isEmpty) { showMessage(media.isEmpty ? '先添加照片或视频' : '全部媒体已导出到系统相册'); return; }
    setState(() => busy = true);
    var exported = 0;
    try {
      if (Platform.isAndroid) {
        for (final item in pending) {
          final mime = mediaMimeType(item.path, item.kind);
          await galleryChannel.invokeMethod<String>('saveToGallery', {'path': item.path, 'name': '${widget.memory.cityName}_${p.basename(item.name)}', 'relativePath': 'Pictures/同行/${widget.memory.cityName}', 'mimeType': mime});
          await TravelStore.instance.markMediaExported(item.id);
          exported++;
        }
      } else {
        final folder = await FilePicker.platform.getDirectoryPath(dialogTitle: '选择 QQ 空间上传文件的导出位置');
        if (folder == null) return;
        final target = Directory(p.join(folder, '同行_${widget.memory.cityName}'));
        await target.create(recursive: true);
        for (final item in pending) { await File(item.path).copy(p.join(target.path, '${widget.memory.cityName}_${p.basename(item.name)}')); await TravelStore.instance.markMediaExported(item.id); exported++; }
      }
      await refresh();
      if (mounted) await showQQGuide(exported);
    } on PlatformException catch (error) {
      if (mounted) showMessage(error.message ?? '保存到系统相册失败');
    } catch (error) {
      if (mounted) showMessage('导出失败：$error');
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> showQQGuide(int exported) async {
    final isAndroid = Platform.isAndroid;
    final title = isAndroid ? '已导出到手机相册' : '已导出到电脑文件夹';
    final steps = isAndroid
        ? '已导出 $exported 项到“图片/同行/${widget.memory.cityName}”。接下来打开 QQ 空间：\n\n1. 进入「我的相册」\n2. 新建或选择「${widget.memory.cityName}」相册\n3. 点「上传照片/视频」\n4. 从系统相册选择刚导出的内容并确认上传\n\nAPP 目前只记录“已导出”，QQ 空间上传需你在 QQ 内确认。'
        : '已导出 $exported 项到你选择的“同行_${widget.memory.cityName}”文件夹。接下来在电脑打开 QQ 空间：\n\n1. 进入「我的相册」\n2. 新建或选择「${widget.memory.cityName}」相册\n3. 点「上传照片/视频」\n4. 选择导出文件夹中的媒体并确认上传\n\nAPP 目前只记录“已导出”，QQ 空间上传需你在 QQ 内确认。';
    await showDialog<void>(context: context, builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(steps),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('知道了'))],
    ));
  }

  Future<void> shareMedia() async {
    if (media.isEmpty) return;
    await Share.shareXFiles(media.map((item) => XFile(item.path)).toList(), text: '${widget.memory.province} · ${widget.memory.cityName} 旅行记录');
  }

  Future<void> deleteTrip() async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('删除这段旅行记录？'), content: const Text('记录和 APP 内保存的照片、视频都会从本机删除。已导出到系统相册的副本不会删除。'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('删除'))]));
    if (confirmed != true) return;
    await TravelStore.instance.deleteTrip(widget.memory.id);
    if (mounted) Navigator.pop(context);
  }

  void showMessage(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.memory.cityName), actions: [IconButton(onPressed: shareMedia, icon: const Icon(Icons.ios_share), tooltip: '系统分享'), IconButton(onPressed: deleteTrip, icon: const Icon(Icons.delete_outline), tooltip: '删除旅行')]),
        body: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(18, 7, 18, 12), child: Row(children: [const Icon(Icons.place, size: 17, color: green), const SizedBox(width: 5), Text('${widget.memory.province} · ${widget.memory.startedAt.year}.${widget.memory.startedAt.month.toString().padLeft(2, '0')}.${widget.memory.startedAt.day.toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 11, color: Colors.black54)), const Spacer(), Text('${media.length} 项', style: const TextStyle(fontSize: 10, color: Colors.black54))])),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [Expanded(child: FilledButton.icon(onPressed: busy ? null : importMedia, icon: const Icon(Icons.add_photo_alternate_outlined), label: Text(busy ? '处理中…' : '添加照片 / 视频'))), const SizedBox(width: 8), OutlinedButton.icon(onPressed: busy ? null : exportToQQ, icon: const Icon(Icons.cloud_upload_outlined), label: const Text('导出到 QQ'))])),
          const Padding(padding: EdgeInsets.fromLTRB(18, 8, 18, 12), child: Align(alignment: Alignment.centerLeft, child: Text('导出后，在 QQ 空间的「我的相册」中选择对应城市相册并确认上传。', style: TextStyle(fontSize: 9, color: Colors.black54)))),
          Expanded(child: media.isEmpty ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.collections_outlined, size: 38, color: green), const SizedBox(height: 8), const Text('这座城市还没有照片或视频', style: TextStyle(fontSize: 12, color: Colors.black54)), const SizedBox(height: 5), TextButton(onPressed: importMedia, child: const Text('从手机选择'))])) : GridView.builder(padding: const EdgeInsets.all(12), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 7, crossAxisSpacing: 7), itemCount: media.length, itemBuilder: (_, index) { final item = media[index]; return ClipRRect(borderRadius: BorderRadius.circular(12), child: Stack(fit: StackFit.expand, children: [if (item.kind == 'image') Image.file(File(item.path), fit: BoxFit.cover, errorBuilder: (_, __, ___) => mediaPlaceholder(item)) else mediaPlaceholder(item), if (item.exportedAt != null) const Positioned(left: 5, top: 5, child: DecoratedBox(decoration: BoxDecoration(color: Color(0xCC294A37), borderRadius: BorderRadius.all(Radius.circular(5))), child: Padding(padding: EdgeInsets.symmetric(horizontal: 5, vertical: 3), child: Text('已导出', style: TextStyle(color: Colors.white, fontSize: 7))))), Positioned(left: 5, right: 5, bottom: 5, child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3), color: Colors.black54, child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 8))))])); })),
        ]),
      );

  Widget mediaPlaceholder(TravelMedia item) => Container(color: const Color(0xFFE8ECE3), child: Center(child: Icon(item.kind == 'video' ? Icons.play_circle_outline : Icons.broken_image_outlined, size: 34, color: green)));
}

String mediaMimeType(String path, String kind) {
  final extension = p.extension(path).toLowerCase();
  if (kind == 'video') {
    if (extension == '.mov') return 'video/quicktime';
    if (extension == '.m4v') return 'video/x-m4v';
    if (extension == '.3gp') return 'video/3gpp';
    return 'video/mp4';
  }
  if (extension == '.jpg' || extension == '.jpeg') return 'image/jpeg';
  if (extension == '.gif') return 'image/gif';
  if (extension == '.webp') return 'image/webp';
  return 'image/png';
}
