import 'package:easy_idama/state/preferences_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('keeps the onboarding flag from the first app version', () async {
    SharedPreferences.setMockInitialValues({'onboardingSeen': true});
    final store = PreferencesStore(await SharedPreferences.getInstance());
    expect(store.onboardingSeen, isTrue);
    expect(store.intent, isNull);
    expect(store.hasInterests, isFalse);
  });

  test('saves answers and notifies listeners', () async {
    SharedPreferences.setMockInitialValues({});
    final store = PreferencesStore(await SharedPreferences.getInstance());
    var notified = 0;
    store.addListener(() => notified++);
    final before = store.interestsKey;

    await store.save(intent: UserIntent.sell, categories: {'Land'}, districts: {'Galle', 'Kandy'});
    expect(store.intent, UserIntent.sell);
    expect(store.categories, {'Land'});
    expect(store.districts, {'Kandy', 'Galle'});
    expect(store.interestsKey, isNot(before));

    await store.save(intent: null, categories: {}, districts: {});
    expect(store.intent, isNull);
    expect(store.hasInterests, isFalse);

    await store.markOnboardingSeen();
    await store.dismissSellBanner();
    expect(store.onboardingSeen, isTrue);
    expect(store.sellBannerDismissed, isTrue);
    expect(notified, 4);
  });
}
