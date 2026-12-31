import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/design/app_design.dart';
import 'package:fluttertrip/design/tripnest_tokens.dart';
import 'package:fluttertrip/widgets/common/tn_parts.dart';

void main() {
  testWidgets('Unstyled widgets follow the TripNest tokens', (tester) async {
    final theme = AppDesign.lightTheme;
    expect(theme.colorScheme.primary, TN.primary);
    expect(theme.colorScheme.error, TN.error);
    const selected = {WidgetState.selected};
    expect(theme.checkboxTheme.fillColor!.resolve(selected), TN.primary);
    expect(theme.chipTheme.color!.resolve(selected), TN.primary);
    expect(theme.chipTheme.showCheckmark, isFalse);
    expect(theme.filledButtonTheme.style!.minimumSize!.resolve({}),
        const Size(64, 52));
  });

  test('Disabled tonal pills stay light', () {
    const disabled = {WidgetState.disabled};
    expect(tnPillButton(tonal: true).backgroundColor!.resolve(disabled),
        TN.surfaceContainerLow);
  });
}
