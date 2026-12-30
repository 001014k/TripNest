import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/auth/account_scope.dart';

void main() {
  testWidgets('Identity change disposes old state; token refresh preserves it',
      (tester) async {
    final identities = StreamController<String?>();
    var created = 0, disposed = 0;
    await tester.pumpWidget(AccountScope(
        initialUserId: 'a',
        identities: identities.stream,
        builder: (_) =>
            Probe(onCreate: () => created++, onDispose: () => disposed++)));
    expect(created, 1);
    identities.add('a');
    await tester.pumpAndSettle();
    expect(created, 1);
    identities.add(null);
    await tester.pumpAndSettle();
    expect(created, 2);
    expect(disposed, 1);
    identities.add('b');
    await tester.pumpAndSettle();
    expect(created, 3);
    expect(disposed, 2);
    await tester.pumpWidget(const SizedBox());
    unawaited(identities.close());
    await tester.pump();
  });
}

class Probe extends StatefulWidget {
  const Probe({super.key, required this.onCreate, required this.onDispose});
  final void Function() onCreate, onDispose;
  @override
  State<Probe> createState() => ProbeState();
}

class ProbeState extends State<Probe> {
  @override
  void initState() {
    super.initState();
    widget.onCreate();
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}
