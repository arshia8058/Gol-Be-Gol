import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../data/fantasy.dart';
import '../data/store.dart';

/// One slot on the pitch (player or empty placeholder).
class PitchSlot {
  const PitchSlot({
    this.name,
    this.image,
    this.subtitle,
    this.badge,
    this.captain = false,
  });
  final String? name;
  final String? image;
  final String? subtitle;
  final String? badge;
  final bool captain;
  bool get isEmpty => name == null || name!.isEmpty;
}

/// Formation pitch: GK at the bottom, forwards at the top. Tapping a slot
/// calls [onSlotTap] with the slot index (pitch order, GK = 0).
class FormationPitch extends StatelessWidget {
  const FormationPitch({
    super.key,
    required this.formation,
    required this.slots,
    this.onSlotTap,
    this.title,
  });
  final Formation formation;
  final Map<int, PitchSlot> slots;
  final void Function(int slot)? onSlotTap;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    // Rows top->bottom: forwards, mids, defs, GK.
    final rows = <List<int>>[];
    var index = 0;
    final groups = formation.slots;
    final byGroup = <PosGroup, List<int>>{};
    for (final g in groups) {
      byGroup.putIfAbsent(g, () => []).add(index++);
    }
    for (final g in [PosGroup.fwd, PosGroup.mid, PosGroup.def, PosGroup.gk]) {
      final row = byGroup[g];
      if (row != null && row.isNotEmpty) rows.add(row);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0B3D22), Color(0xFF062B17)],
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Stack(
          children: [
            // Pitch markings.
            Positioned.fill(child: CustomPaint(painter: _PitchMarkings())),
            Column(
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  digits(formation.name, fa: app.fa),
                  style: const TextStyle(
                    color: Color(0xFF39FF88),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                for (final row in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (final slot in row)
                          _slotWidget(context, slot, groups[slot]),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _slotWidget(BuildContext context, int slot, PosGroup group) {
    final app = context.app;
    final data = slots[slot] ?? const PitchSlot();
    final empty = data.isEmpty;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onSlotTap == null ? null : () => onSlotTap!(slot),
      child: SizedBox(
        width: 68,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: empty
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: empty ? Colors.white54 : const Color(0xFF00E65C),
                      width: 2,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: empty
                      ? const Icon(
                          Icons.add_rounded,
                          color: Colors.white70,
                          size: 22,
                        )
                      : (data.image != null && data.image!.startsWith('http'))
                      ? ClipOval(
                          child: Image.network(
                            data.image!,
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _initials(data.name!),
                          ),
                        )
                      : _initials(data.name!),
                ),
                if (data.captain)
                  PositionedDirectional(
                    end: -4,
                    top: -4,
                    child: Container(
                      width: 18,
                      height: 18,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFC531),
                        shape: BoxShape.circle,
                      ),
                      child: const Text(
                        'C',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                if (data.badge != null)
                  PositionedDirectional(
                    start: -6,
                    bottom: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00E65C),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        data.badge!,
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF02150A),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                empty
                    ? switch (group) {
                        PosGroup.gk => app.s.goalkeeper,
                        PosGroup.def => app.s.defenders,
                        PosGroup.mid => app.s.midfielders,
                        PosGroup.fwd => app.s.forwards,
                      }
                    : data.name!.split(' ').last,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (data.subtitle != null)
              Text(
                data.subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 9),
              ),
          ],
        ),
      ),
    );
  }

  Widget _initials(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    final text = words.length == 1
        ? words.first.characters.take(2).toString()
        : '${words.first.characters.first}${words.last.characters.first}';
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: Color(0xFF062B17),
      ),
    );
  }
}

class _PitchMarkings extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawLine(
      Offset(12, size.height / 2),
      Offset(size.width - 12, size.height / 2),
      paint,
    );
    canvas.drawCircle(Offset(size.width / 2, size.height / 2), 42, paint);
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.28, 6, size.width * 0.44, 44),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.28, size.height - 50, size.width * 0.44, 44),
      paint,
    );
  }

  @override
  bool shouldRepaint(_PitchMarkings oldDelegate) => false;
}
