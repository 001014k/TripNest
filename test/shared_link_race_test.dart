import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/services/shared_links/shared_link_service.dart';
import 'package:fluttertrip/viewmodels/shared_links/shared_link_viewmodel.dart';
import 'package:fluttertrip/models/shared_links/shared_link_model.dart';

class Service extends SharedLinkService {
  final reads = <Completer<List<SharedLinkModel>>>[];
  final deletes = <Completer<void>>[];
  @override
  Future<List<SharedLinkModel>> loadSharedLinks() {
    final c = Completer<List<SharedLinkModel>>();
    reads.add(c);
    return c.future;
  }

  @override
  Future<void> deleteSharedLink(String id) {
    final c = Completer<void>();
    deletes.add(c);
    return c.future;
  }
}

SharedLinkModel link(String id) => SharedLinkModel(
    id: id,
    userId: 'user',
    url: 'https://example.com/$id',
    platform: 'Blog',
    createdAt: DateTime(2026));
Future<void> tick() => Future<void>.delayed(Duration.zero);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
        url: 'https://example.supabase.co',
        publishableKey: 'test',
        authOptions: const FlutterAuthClientOptions(
            autoRefreshToken: false, detectSessionInUri: false));
  });
  tearDownAll(() => Supabase.instance.dispose());
  test('Delete invalidates older read and coalesces repeated taps', () async {
    final s = Service();
    final vm = SharedLinkViewModel(service: s);
    addTearDown(vm.dispose);
    vm.sharedLinks = [link('a')];
    final read = vm.loadSharedLinks();
    final deletion = vm.deleteLink('a');
    final repeated = vm.deleteLink('a');
    await tick();
    expect(s.deletes, hasLength(1));
    s.reads.first.complete([link('a')]);
    await read;
    expect(vm.sharedLinks, isEmpty);
    await vm.loadSharedLinks();
    expect(s.reads, hasLength(1));
    s.deletes.first.complete();
    await tick();
    s.reads.last.complete([]);
    await Future.wait([deletion, repeated]);
    expect(vm.sharedLinks, isEmpty);
    expect(vm.isLoadingLinks, isFalse);
  });
  test('Failed deletion restores original order and queued delete still runs',
      () async {
    final s = Service();
    final vm = SharedLinkViewModel(service: s);
    addTearDown(vm.dispose);
    vm.sharedLinks = [link('a'), link('b')];
    final first = vm.deleteLink('a');
    await tick();
    s.deletes.first.completeError(StateError('denied'));
    await first;
    expect(vm.sharedLinks.map((l) => l.id), ['a', 'b']);
    final second = vm.deleteLink('b');
    await tick();
    s.deletes.last.complete();
    await tick();
    s.reads.last.complete([link('a')]);
    await second;
    expect(vm.sharedLinks.map((l) => l.id), ['a']);
  });
  test('Dispose ignores late read and prevents queued mutation', () async {
    final s = Service();
    final vm = SharedLinkViewModel(service: s);
    var notifications = 0;
    vm.addListener(() => notifications++);
    final read = vm.loadSharedLinks();
    final queued = vm.deleteLink('a');
    vm.dispose();
    final before = notifications;
    s.reads.first.complete([link('a')]);
    await read;
    await queued;
    expect(vm.sharedLinks, isEmpty);
    expect(notifications, before);
    expect(s.deletes, isEmpty);
  });
}
