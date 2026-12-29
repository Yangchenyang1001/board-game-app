/// 首页撕页便签。线圈、底页和骰子固定，只有纸张随手势离开。
library;

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/poster_theme.dart';
import 'die_button.dart';

class NoticeBoardHero extends StatefulWidget {
  const NoticeBoardHero({super.key, required this.onRoll, this.onFlip});
  final VoidCallback onRoll;
  final VoidCallback? onFlip;
  @override
  State<NoticeBoardHero> createState() => _NoticeBoardHeroState();
}

typedef _Note = ({
  String title,
  String subtitle,
  String sticker,
  String seal,
  String mark,
  Color paper,
  Color accent
});
const _notes = <_Note>[
  (
    title: '摆局',
    subtitle: '一桌好友，马上开局。',
    sticker: 'TableUp',
    seal: '开桌',
    mark: 'OPEN',
    paper: Poster.cream,
    accent: Poster.yellow
  ),
  (
    title: '桌游派对',
    subtitle: '连上同一 Wi-Fi，邀请好友入座。',
    sticker: 'PARTY!',
    seal: '同桌',
    mark: 'PLAY',
    paper: Color(0xFFFFE274),
    accent: Poster.cream
  ),
  (
    title: '胡闹运动会',
    subtitle: '先看技能，再选搭档上场。',
    sticker: 'MA  /  2–6P',
    seal: '竞速',
    mark: 'RACE',
    paper: Color(0xFFFFE1BF),
    accent: Poster.yellow
  ),
  (
    title: '宝石对决',
    subtitle: '白框买得起，红框还差筹码。',
    sticker: 'SD  /  2P',
    seal: '对决',
    mark: 'DUEL',
    paper: Color(0xFFD8E8FF),
    accent: Poster.cream
  ),
];

class _NoticeBoardHeroState extends State<NoticeBoardHero>
    with SingleTickerProviderStateMixin {
  late final _peel = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 410));
  int _index = 0;
  double _drag = 0;
  bool _turning = false;

  Future<void> _turn() async {
    if (_turning) return;
    _turning = true;
    widget.onFlip?.call();
    if (!MediaQuery.disableAnimationsOf(context)) {
      try {
        await _peel.animateTo(1, curve: Curves.easeInOutCubic).orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _index = (_index + 1) % _notes.length;
      _peel.value = 0;
      _turning = false;
    });
  }

  void _cancel() {
    if (!_turning)
      _peel.animateBack(0,
          duration: const Duration(milliseconds: 145), curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _peel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.05,
        child: SizedBox(
            height: 214,
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                  width: 330,
                  height: 222,
                  child: Stack(clipBehavior: Clip.none, children: [
                    for (final i in [2, 1])
                      Positioned(
                          left: 4 + i * 2.0,
                          right: 7 - i * 2.0,
                          top: 22,
                          bottom: 13 - i * 4.0,
                          child: DecoratedBox(
                              decoration: BoxDecoration(
                                  color: _notes[(_index + i) % _notes.length]
                                      .paper,
                                  borderRadius: BorderRadius.circular(14),
                                  border:
                                      Border.all(color: Poster.ink, width: 2.5),
                                  boxShadow: i == 2
                                      ? const [
                                          BoxShadow(
                                              color: Poster.ink,
                                              offset: Offset(3, 3))
                                        ]
                                      : null))),
                    Positioned(
                        left: 3,
                        right: 7,
                        top: 13,
                        bottom: 13,
                        child: Semantics(
                            button: true,
                            label:
                                '便签 ${_index + 1} / ${_notes.length}，${_notes[_index].title}，点按或上滑撕页',
                            child: GestureDetector(
                              key: const ValueKey('home-note'),
                              behavior: HitTestBehavior.opaque,
                              onTap: _turn,
                              onVerticalDragStart: (_) {
                                _drag = 0;
                              },
                              onVerticalDragUpdate: (e) {
                                if (_turning) return;
                                _drag = math.max(0, _drag - e.delta.dy);
                                if (!reduced)
                                  _peel.value = (_drag / 190).clamp(0, .60);
                              },
                              onVerticalDragEnd: (e) {
                                if (_drag >= 44 ||
                                    (e.primaryVelocity ?? 0) < -420) {
                                  _turn();
                                } else {
                                  _cancel();
                                }
                              },
                              onVerticalDragCancel: _cancel,
                              child: AnimatedBuilder(
                                  animation: _peel,
                                  child: _Sheet(_index),
                                  builder: (context, child) {
                                    final t = _peel.value;
                                    return Stack(
                                        fit: StackFit.expand,
                                        clipBehavior: Clip.none,
                                        children: [
                                          if (t > 0)
                                            ExcludeSemantics(
                                                child: _Sheet((_index + 1) %
                                                    _notes.length)),
                                          if (t == 0)
                                            child!
                                          else
                                            Transform.translate(
                                                offset: Offset(
                                                    36 * t * t, -186 * t * t),
                                                child: Transform.rotate(
                                                    angle: .18 * t,
                                                    alignment:
                                                        Alignment.topRight,
                                                    child: Opacity(
                                                        opacity: (1.0 -
                                                                (t - .55) * 2.3)
                                                            .clamp(0, 1),
                                                        child: ClipPath(
                                                            clipper:
                                                                _TearEdge(t),
                                                            child: child)))),
                                        ]);
                                  }),
                            ))),
                    Positioned(
                        left: 3,
                        right: 7,
                        top: 13,
                        height: 32,
                        child: IgnorePointer(
                            child: DecoratedBox(
                                decoration: BoxDecoration(
                                    color: Poster.yellow,
                                    borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(14)),
                                    border: Border.all(
                                        width: 2.5, color: Poster.ink)),
                                child: Padding(
                                    padding:
                                        const EdgeInsets.fromLTRB(12, 0, 9, 0),
                                    child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('0${_index + 1} / 04',
                                              style: PosterText.data
                                                  .copyWith(fontSize: 12)),
                                          Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text('撕一页',
                                                    style: PosterText.label
                                                        .copyWith(
                                                            fontSize: 12)),
                                                const Icon(
                                                    Icons.north_east_rounded,
                                                    size: 14,
                                                    color: Poster.ink),
                                              ])
                                        ]))))),
                    for (int i = 0; i < 5; i++)
                      Positioned(
                          top: 1,
                          left: 92 + i * 33.0,
                          child: IgnorePointer(
                              child: Stack(
                                  alignment: Alignment.bottomCenter,
                                  children: [
                                Container(
                                    width: 15,
                                    height: 15,
                                    decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Poster.ink)),
                                Container(
                                    width: 10,
                                    height: 31,
                                    margin: const EdgeInsets.only(bottom: 3),
                                    decoration: BoxDecoration(
                                        color: Poster.cream,
                                        border: Border.all(
                                            width: 2.5, color: Poster.ink),
                                        borderRadius:
                                            BorderRadius.circular(8))),
                              ]))),
                    Positioned(
                        right: 13,
                        bottom: 8,
                        child: Transform.rotate(
                            angle: .09,
                            child: DieButton(
                                size: 69,
                                leading: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(6, 16, 3, 0),
                                  child: Text('掷骰',
                                      style: PosterText.caption.copyWith(
                                          fontSize: 12, color: Poster.ink)),
                                ),
                                showHint: false,
                                onRoll: widget.onRoll))),
                  ])),
            )));
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet(this.index);
  final int index;
  @override
  Widget build(BuildContext context) {
    final note = _notes[index];
    return RepaintBoundary(
        child: DecoratedBox(
            decoration: BoxDecoration(
                color: note.paper,
                border: Border.all(color: Poster.ink, width: 2.5),
                borderRadius: BorderRadius.circular(14)),
            child: CustomPaint(
                painter: const _Print(),
                child: Stack(children: [
                  Positioned(
                      left: 19,
                      top: 44,
                      width: 198,
                      height: 72,
                      child: FittedBox(
                          fit: BoxFit.contain,
                          alignment: Alignment.centerLeft,
                          child: Text(note.title,
                              style: TextStyle(
                                  fontSize: index == 0 ? 78 : 60,
                                  height: 1.03,
                                  fontFamily: PosterText.titleFamily,
                                  color: Poster.ink,
                                  shadows: [
                                    Shadow(
                                        offset: const Offset(3, 3),
                                        color: note.accent)
                                  ])))),
                  Positioned(
                      left: 21,
                      top: 119,
                      width: 229,
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(note.subtitle,
                              style: PosterText.body.copyWith(
                                  fontSize: 14,
                                  height: 1.2,
                                  fontWeight: FontWeight.w800)))),
                  Positioned(
                      left: 20,
                      bottom: 15,
                      child: Transform.rotate(
                          angle: -.055,
                          child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                  color: note.accent,
                                  border:
                                      Border.all(color: Poster.ink, width: 2),
                                  borderRadius: BorderRadius.circular(4),
                                  boxShadow: const [
                                    BoxShadow(
                                        color: Poster.ink, offset: Offset(2, 2))
                                  ]),
                              child: Text(note.sticker,
                                  style: PosterText.data.copyWith(
                                      fontSize: 20,
                                      height: 1,
                                      fontFamilyFallback:
                                          PosterText.bodyFallback))))),
                  Positioned(
                      right: 26,
                      top: 51,
                      child: Transform.rotate(
                          angle: -.22,
                          child: Container(
                              width: 57,
                              height: 57,
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: const Color(0xFFA03114),
                                      width: 2.5)),
                              child: DecoratedBox(
                                  decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: const Color(0xFFA03114))),
                                  child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(note.seal,
                                            style: const TextStyle(
                                                fontSize: 17,
                                                height: 1.1,
                                                fontFamily:
                                                    PosterText.titleFamily,
                                                color: Color(0xFFA03114))),
                                        Text(note.mark,
                                            style: PosterText.data.copyWith(
                                                fontSize: 9,
                                                color:
                                                    const Color(0xFFA03114))),
                                      ]))))),
                ]))));
  }
}

class _Print extends CustomPainter {
  const _Print();
  @override
  void paint(Canvas canvas, Size size) {
    final dots = Paint()..color = const Color(0x30F06C26);
    for (int j = 0; j < 12; j++) {
      for (int i = 0; i < 13; i++) {
        canvas.drawCircle(
            Offset(203 + 8.0 * i, 42 + 7.0 * j), 1.5 * (1 - j / 14), dots);
      }
    }
    final ink = Paint()
      ..color = const Color(0x6648311E)
      ..strokeWidth = 1;
    for (double x = 10; x < size.width - 10; x += 8) {
      canvas.drawLine(Offset(x, 37), Offset(x + 4, 37), ink);
    }
    canvas.drawLine(const Offset(21, 141), const Offset(239, 141), ink);
  }

  @override
  bool shouldRepaint(_Print old) => false;
}

class _TearEdge extends CustomClipper<Path> {
  const _TearEdge(this.progress);
  final double progress;
  @override
  Path getClip(Size s) {
    final p = Path()..moveTo(0, s.height);
    for (int i = 0; i <= 64; i++) {
      final x = i / 64;
      final edge = (progress * 1.5 + x * .36 - .36).clamp(0.0, 1.0);
      p.lineTo(s.width * x, edge * (s.height + 8) - (i.isEven ? 0 : 3));
    }
    return p
      ..lineTo(s.width, s.height)
      ..close();
  }

  @override
  bool shouldReclip(_TearEdge old) => old.progress != progress;
}
