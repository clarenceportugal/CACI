// Helper file for screen orientation locking
// Uses conditional imports for web and non-web platforms

import 'screen_orientation_helper_stub.dart'
    if (dart.library.html) 'screen_orientation_helper_web.dart' as helper;

Future<void> lockScreenOrientation() => helper.lockScreenOrientation();
Future<void> unlockScreenOrientation() => helper.unlockScreenOrientation();













