/// Perudo bid model.
///
/// Faces: 1 = Paco (the ace, wild unless in a palifico round), 2..6 normal.
class Bid {
  final int qty;
  final int face;

  const Bid(this.qty, this.face);

  bool get isPaco => face == 1;

  @override
  String toString() => '$qty×${face == 1 ? "Paco" : face}';

  Map<String, dynamic> toJson() => {'qty': qty, 'face': face};

  static Bid fromJson(Map<String, dynamic> j) =>
      Bid(j['qty'] as int, j['face'] as int);

  @override
  bool operator ==(Object other) =>
      other is Bid && other.qty == qty && other.face == face;

  @override
  int get hashCode => Object.hash(qty, face);
}
