import 'package:flutter/material.dart';
import 'package:perudo_engine/perudo_engine.dart';

import 'die_widget.dart';

/// Bottom sheet that lets a player compose a legal raise.
class BidPickerSheet extends StatefulWidget {
  const BidPickerSheet({
    super.key,
    required this.previous,
    required this.totalDice,
    required this.palificoRound,
    required this.bidderMayChangeFace,
  });

  final Bid? previous;
  final int totalDice;
  final bool palificoRound;
  final bool bidderMayChangeFace;

  @override
  State<BidPickerSheet> createState() => _BidPickerSheetState();
}

class _BidPickerSheetState extends State<BidPickerSheet> {
  int face = 2;
  int qty = 1;

  int _minQty(int f) {
    final raises = PerudoRules.legalRaises(
      previous: widget.previous,
      palificoRound: widget.palificoRound,
      bidderMayChangeFace: widget.bidderMayChangeFace,
      totalDice: widget.totalDice,
    ).where((b) => b.face == f).map((b) => b.qty).toList()
      ..sort();
    return raises.isEmpty ? -1 : raises.first;
  }

  int _maxQty(int f) {
    final raises = PerudoRules.legalRaises(
      previous: widget.previous,
      palificoRound: widget.palificoRound,
      bidderMayChangeFace: widget.bidderMayChangeFace,
      totalDice: widget.totalDice,
    ).where((b) => b.face == f).map((b) => b.qty).toList()
      ..sort();
    return raises.isEmpty ? -1 : raises.last;
  }

  @override
  void initState() {
    super.initState();
    // Start from the smallest legal bid.
    for (var f = 2; f <= 6; f++) {
      final mn = _minQty(f);
      if (mn > 0) {
        face = f;
        qty = mn;
        return;
      }
    }
    for (var f = 1; f <= 6; f++) {
      final mn = _minQty(f);
      if (mn > 0) {
        face = f;
        qty = mn;
        return;
      }
    }
  }

  void _selectFace(int f) {
    final mn = _minQty(f);
    if (mn < 0) return;
    setState(() {
      face = f;
      final mx = _maxQty(f);
      qty = qty.clamp(mn, mx);
      if (qty < mn) qty = mn;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mn = _minQty(face);
    final mx = _maxQty(face);
    final valid = mn >= 0 && qty >= mn && qty <= mx;
    final prev = widget.previous;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('La tua dichiarazione',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              prev == null
                  ? 'Sei il primo: dichiara quanti dadi di un valore ci sono sul tavolo.'
                  : 'Devi superare ${prev.toString()}${widget.palificoRound && !widget.bidderMayChangeFace ? " (round Palifico: solo quantità)" : ""}',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var f = 1; f <= 6; f++)
                  _FaceButton(
                    face: f,
                    selected: f == face,
                    enabled: _minQty(f) >= 0,
                    onTap: () => _selectFace(f),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  onPressed:
                      valid && qty > mn ? () => setState(() => qty--) : null,
                  icon: const Icon(Icons.remove),
                ),
                SizedBox(
                  width: 96,
                  child: Text(
                    '$qty × ${face == 1 ? "Paco" : face.toString()}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                IconButton.filledTonal(
                  onPressed:
                      valid && qty < mx ? () => setState(() => qty++) : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (mn >= 0)
              Text(
                'Minimo legale per questo valore: $mn — massimo: $mx',
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: valid
                  ? () => Navigator.of(context).pop(Bid(qty, face))
                  : null,
              icon: const Icon(Icons.campaign),
              label: Text('Dichiara $qty × ${face == 1 ? "Paco" : face}'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FaceButton extends StatelessWidget {
  const _FaceButton({
    required this.face,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final int face;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? scheme.primary : Colors.transparent,
            width: 3,
          ),
        ),
        child: DieWidget(value: face, size: 42, dim: !enabled),
      ),
    );
  }
}
