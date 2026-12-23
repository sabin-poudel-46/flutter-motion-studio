import 'advanced.dart';
import 'assistant.dart';
import 'authentication.dart';
import 'charts.dart';
import 'commerce.dart';
import 'entry.dart';
import 'finance.dart';
import 'gaming.dart';
import 'home.dart';
import 'learning.dart';
import 'loading.dart';
import 'media.dart';
import 'messaging.dart';
import 'microinteractions.dart';
import 'navigation.dart';
import 'productivity.dart';
import 'profile.dart';
import 'security.dart';
import 'settings.dart';
import 'travel.dart';
import 'weather.dart';
import 'wellness.dart';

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
  ...commerceEntries,
  ...financeEntries,
  ...travelEntries,
  ...messagingEntries,
  ...mediaEntries,
  ...chartsEntries,
  ...learningEntries,
  ...wellnessEntries,
  ...weatherEntries,
  ...productivityEntries,
  ...gamingEntries,
  ...securityEntries,
  ...assistantEntries,
  ...homeEntries,
];

/// Categories that have something to show, in display order.
final List<MotionCategory> categories = [
  for (final c in MotionCategory.values)
    if (catalog.any((e) => e.category == c)) c,
];
