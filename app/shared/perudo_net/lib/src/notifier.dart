/// Minimal listener plumbing so the network services stay pure Dart (no
/// Flutter dependency) and can be tested with `dart test` over real sockets.
mixin MiniNotifier {
  final List<void Function()> _listeners = [];

  void addListener(void Function() cb) => _listeners.add(cb);

  void removeListener(void Function() cb) => _listeners.remove(cb);

  void notifyListeners() {
    for (final l in List.of(_listeners)) {
      l();
    }
  }
}
