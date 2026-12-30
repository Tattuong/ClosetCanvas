import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'coin_hud.dart';
import 'shop.dart';
import 'ui.dart';
import 'wallet.dart';
import 'play.dart';
import 'package:image_picker/image_picker.dart';

const layers = ['Top', 'Bottom', 'Shoes'];
const pieces = [
  ['Marinière', 'Citrus tee', 'Cloud knit', 'Olive shirt', 'Plum polo'],
  ['Wide denim', 'Midi skirt', 'Linen trousers', 'Pleated skirt', 'Dark jeans'],
  ['Retro trainers', 'Cherry heels', 'Tennis shoes', 'Loafers', 'Sand boots'],
];
const colors = [
  [0xfffaf7ee, 0xffff6026, 0xffb7d6ed, 0xff8b9367, 0xff802e50],
  [0xff325383, 0xffb86745, 0xffe0cdaa, 0xff494539, 0xff263043],
  [0xffe57642, 0xffb22d39, 0xfff9f7ed, 0xff473029, 0xffba8760],
];
Future<void> initialize(Wallet w) async {}
List<int> selection(Wallet w) => List<int>.from(w.value('look') ?? [0, 0, 0]);
Future<bool> saveLook(Wallet w, List<int> look, String occasion) =>
    w.change((s, list) {
      final id = look.join('-');
      if (list.any((e) => e['id'] == id)) return false;
      list.insert(0, {
        'id': id,
        'look': look,
        'occasion': occasion,
        'date': w.today,
      });
      if (s['award.$id'] != true) {
        w.reward(s);
        s['award.$id'] = true;
      }
      return true;
    });

class Home extends StatefulWidget {
  final Wallet w;
  final Play p;
  const Home(this.w, this.p, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Wallet get w => widget.w;
  final locks = <int>{};
  String occasion = 'Everyday';
  List<int> get look => selection(w);
  List<Map> photos(int i) => List<Map>.from(w.value('pics$i') ?? []);
  List<int> choices(int i) => [
    0,
    1,
    2,
    3,
    4,
    ...photos(i).map((p) => p['id'] as int),
  ];
  String name(int i, int j) =>
      j < 5 ? pieces[i][j] : photos(i).firstWhere((p) => p['id'] == j)['name'];
  Future<void> shift(int i, int delta) async {
    if (locks.contains(i)) return;
    final ids = choices(i), next = look;
    next[i] = ids[(ids.indexOf(next[i]) + delta) % ids.length];
    await w.save('look', next);
  }

  Future<void> add(int i) async {
    try {
      final pic = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 850,
        maxHeight: 850,
        imageQuality: 86,
      );
      if (pic == null || !mounted) return;
      String title = 'My ${layers[i].toLowerCase()}';
      final result = await form<String>(
        context,
        'Add to wardrobe',
        (c, set) => Column(
          children: [
            input('Name', title, (v) => set(() => title = v), limit: 26),
            FilledButton(
              onPressed: title.trim().isEmpty
                  ? null
                  : () => Navigator.pop(c, title.trim()),
              child: const Text('Add piece'),
            ),
          ],
        ),
      );
      if (result == null) return;
      final id = DateTime.now().millisecondsSinceEpoch;
      await w.box.put('photo.$id', await pic.readAsBytes());
      await w.change((s, list) {
        s['app.pics$i'] = [
          ...photos(i),
          {'id': id, 'name': result},
        ];
        s['app.look'] = look..[i] = id;
      });
    } catch (_) {
      if (mounted) {
        toast(context, 'Could not load that photo. Try a different image.');
      }
    }
  }

  Future<void> rack(int i) => form<void>(
    context,
    layers[i],
    (c, set) => Column(
      children: [
        FilledButton.icon(
          onPressed: () {
            Navigator.pop(c);
            add(i);
          },
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: const Text('Import photo'),
        ),
        for (final j in choices(i))
          ListTile(
            leading: SizedBox(width: 52, height: 50, child: piece(i, j)),
            title: Text(name(i, j)),
            onTap: () {
              w.save('look', look..[i] = j);
              Navigator.pop(c);
            },
            trailing: j < 5
                ? null
                : IconButton(
                    tooltip: 'Remove photo',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (w.groups.any((e) => e['look'][i] == j)) {
                        toast(context, 'Remove looks using this photo first.');
                        Navigator.pop(c);
                        return;
                      }
                      if (!await confirm(c, 'Remove this photo?')) return;
                      if (c.mounted) Navigator.pop(c);
                      await w.change((s, l) {
                        s['app.pics$i'] = photos(i)
                          ..removeWhere((p) => p['id'] == j);
                        if (look[i] == j) s['app.look'] = look..[i] = 0;
                      });
                      await w.box.delete('photo.$j');
                    },
                  ),
          ),
      ],
    ),
  );
  Widget piece(int i, int j) => j < 5
      ? CustomPaint(
          size: Size.infinite,
          painter: Garment(i, j, w.mark(const Color(0xff32272b))),
        )
      : Image.memory(
          w.box.get('photo.$j'),
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
        );
  Future<void> saved() => form<void>(
    context,
    'Lookbook',
    (c, set) => ListenableBuilder(
      listenable: w,
      builder: (_, _) => Column(
        children: [
          if (w.groups.isEmpty)
            const Text('Save a combination to wear it again.'),
          for (final m in w.groups)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text("${m['occasion']} · ${m['date']}"),
              subtitle: Text(
                [for (int i = 0; i < 3; i++) name(i, m['look'][i])].join(' / '),
              ),
              onTap: () {
                setState(() {
                  locks.clear();
                  occasion = m['occasion'];
                });
                w.save('look', m['look']);
                Navigator.pop(c);
              },
              trailing: IconButton(
                tooltip: 'Delete look',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (await confirm(c, 'Delete look?')) await w.remove(m['id']);
                },
              ),
            ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final outfit = look;
    return Scaffold(
      backgroundColor: w.surface(const Color(0xfff7f1e6)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'CLOSET\nCANVAS',
                        style: txt(
                          22,
                          w.tone,
                          980,
                        ).copyWith(height: .88, letterSpacing: -1),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Lookbook',
                      onPressed: saved,
                      icon: const Icon(Icons.collections_bookmark_outlined),
                    ),
                    space,
                    CoinButton(w, () => openShop(context, w, widget.p)),
                  ],
                ),
                gap,
                const Divider(height: 1, color: ink),
                for (final (i, j) in outfit.indexed) ...[
                  SizedBox(
                    height: [168.0, 188.0, 102.0][i],
                    child: Row(
                      children: [
                        SizedBox(
                          width: 83,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '0${i + 1}  ${layers[i].toUpperCase()}',
                                style: txt(10, w.tone),
                              ),
                              Flexible(
                                child: Text(
                                  name(i, j),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'serif',
                                    fontSize: 16,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                              if (w.active(Item.toolA) && j < 5)
                                Text(
                                  '#${colors[i][j].toRadixString(16).substring(2)}',
                                  style: txt(11),
                                ),
                              SizedBox(
                                height: 40,
                                child: IconButton(
                                  tooltip: 'Lock ${layers[i]}',
                                  onPressed: () => setState(() {
                                    if (!locks.remove(i)) locks.add(i);
                                  }),
                                  icon: Icon(
                                    locks.contains(i)
                                        ? Icons.lock
                                        : Icons.lock_open,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: locks.contains(i) ? null : () => rack(i),
                            onHorizontalDragEnd: (d) =>
                                shift(i, d.primaryVelocity! < 0 ? 1 : -1),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: piece(i, j),
                            ),
                          ),
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              tooltip: 'Next ${layers[i]}',
                              icon: const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 18,
                              ),
                              onPressed: locks.contains(i)
                                  ? null
                                  : () => shift(i, 1),
                            ),
                            IconButton(
                              tooltip: 'Choose ${layers[i]}',
                              onPressed: locks.contains(i)
                                  ? null
                                  : () => rack(i),
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                ],
                gap,
                Text(
                  'Swipe to change a layer. Tap it for your wardrobe.',
                  style: txt(13, mist, 650),
                ),
                Wrap(
                  spacing: 5,
                  children: [
                    for (final label in [
                      'Everyday',
                      'Office',
                      'Evening',
                      'Travel',
                    ])
                      ChoiceChip(
                        showCheckmark: false,
                        label: Text(label),
                        selected: occasion == label,
                        onSelected: (_) => setState(() => occasion = label),
                      ),
                  ],
                ),
                Row(
                  children: [
                    if (w.active(Item.toolB))
                      IconButton(
                        tooltip: 'Shuffle',
                        onPressed: () {
                          final r = math.Random();
                          w.save('look', [
                            for (int i = 0; i < 3; i++)
                              locks.contains(i)
                                  ? outfit[i]
                                  : choices(i)[r.nextInt(choices(i).length)],
                          ]);
                        },
                        icon: const Icon(Icons.shuffle),
                      ),
                    if (w.active(Item.toolC))
                      IconButton(
                        tooltip: 'Copy list',
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(
                              text: [
                                for (int i = 0; i < 3; i++) name(i, outfit[i]),
                              ].join('\n'),
                            ),
                          );
                          toast(context, 'Packing list copied');
                        },
                        icon: const Icon(Icons.copy),
                      ),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () async {
                          final ok = await saveLook(w, outfit, occasion);
                          if (context.mounted) {
                            toast(
                              context,
                              ok
                                  ? 'Added to lookbook'
                                  : 'Already in your lookbook',
                            );
                          }
                        },
                        icon: const Icon(Icons.bookmark_add_outlined),
                        label: const Text('Save look'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Garment extends CustomPainter {
  final int i, j;
  final Color edge;
  Garment(this.i, this.j, this.edge);
  @override
  void paint(Canvas c, Size s) {
    final scale = math.min(s.width / 150, s.height / (i == 2 ? 74 : 155));
    c.translate(s.width / 2, s.height / 2);
    c.scale(scale);
    c.translate(-75, i == 2 ? -37 : -77);
    final body = Color(colors[i][j]);
    final outline = Paint()
      ..color = edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round;
    void shape(Path p) {
      c.drawPath(p, Paint()..color = body);
      c.drawPath(p, outline);
    }

    if (i == 0) {
      final p = Path()
        ..moveTo(55, 8)
        ..quadraticBezierTo(75, 32, 95, 8)
        ..lineTo(126, 21)
        ..lineTo(149, j == 2 ? 116 : 59)
        ..lineTo(125, j == 2 ? 120 : 67)
        ..lineTo(116, 47)
        ..lineTo(120, 144)
        ..quadraticBezierTo(75, 151, 30, 144)
        ..lineTo(34, 47)
        ..lineTo(24, j == 2 ? 120 : 67)
        ..lineTo(1, j == 2 ? 116 : 59)
        ..lineTo(24, 21)
        ..close();
      shape(p);
      c.save();
      c.clipPath(p);
      if (j == 0) {
        for (double y = 35; y < 148; y += 14) {
          c.drawRect(
            Rect.fromLTWH(0, y, 150, 5),
            Paint()..color = const Color(0xff202c56),
          );
        }
      }
      if (j >= 3) {
        c.drawLine(const Offset(75, 22), const Offset(75, 148), outline);
        for (double y = 31; y < 140; y += 15) {
          c.drawCircle(Offset(72, y), 2, Paint()..color = Colors.white);
        }
      }
      c.drawPath(
        Path()
          ..moveTo(55, 8)
          ..quadraticBezierTo(75, 49, 95, 8),
        outline,
      );
      c.restore();
    } else if (i == 1) {
      final p = Path()
        ..moveTo(40, 2)
        ..lineTo(110, 2)
        ..lineTo(132, 149);
      if (j.isEven) {
        p
          ..lineTo(83, 152)
          ..lineTo(75, 49)
          ..lineTo(68, 152);
      }
      p
        ..lineTo(18, 149)
        ..close();
      shape(p);
      c.drawLine(const Offset(39, 12), const Offset(111, 12), outline);
      c.drawCircle(const Offset(75, 7), 3, Paint()..color = gold);
      for (int x in [40, 110]) {
        c.drawLine(
          Offset(x.toDouble(), 35),
          Offset(x == 40 ? 56 : 94, 13),
          outline,
        );
      }
    } else {
      for (int k = 0; k < 2; k++) {
        c.save();
        c.translate(7.0 + k * 66, 4.0 + k * 9);
        shape(
          Path()
            ..moveTo(2, 16)
            ..lineTo(18, 21)
            ..lineTo(29, 9)
            ..lineTo(48, 34)
            ..quadraticBezierTo(64, 38, 59, 50)
            ..lineTo(2, 50)
            ..close(),
        );
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(0, 48, 61, 7),
            const Radius.circular(3),
          ),
          Paint()..color = edge,
        );
        for (double y = 22; y < 35; y += 5) {
          c.drawLine(
            Offset(y - 2, y),
            Offset(y + 10, y - 4),
            Paint()
              ..strokeWidth = 2
              ..color = Colors.white,
          );
        }
        c.restore();
      }
    }
  }

  @override
  bool shouldRepaint(Garment old) =>
      i != old.i || j != old.j || edge != old.edge;
}
