import 'advanced.dart';
import 'authentication.dart';
import 'entry.dart';
import 'loading.dart';
import 'microinteractions.dart';
import 'navigation.dart';
import 'profile.dart';
import 'settings.dart';

export 'entry.dart';

/// Every component in the library, in display order.
final List<MotionEntry> catalog = [
  ...authenticationEntries,
  ...profileEntries,
  ...navigationEntries,
  ...settingsEntries,
  ...loadingEntries,
  ...microinteractionEntries,
  ...advancedEntries,
];
