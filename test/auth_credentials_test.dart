import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/services/auth/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
        url: 'https://example.supabase.co',
        publishableKey: 'test',
        authOptions: const FlutterAuthClientOptions(autoRefreshToken: false));
  });
  tearDownAll(() => Supabase.instance.dispose());
  test('Legacy plaintext password is erased and never saved again', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('password', 'legacy');
    final service = AuthService();
    expect((await service.loadUserCredentials())['password'], '');
    expect(prefs.containsKey('password'), false);
    await service.saveUserCredentials('a@example.com', 'new password', true);
    expect(prefs.containsKey('password'), false);
    expect(prefs.getString('email'), 'a@example.com');
    await service.saveUserCredentials('a@example.com', 'new password', false);
    expect(prefs.containsKey('email'), false);
  });
}
