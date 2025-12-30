// Web implementation using Screen Orientation API
import 'dart:html' as html;

Future<void> lockScreenOrientation() async {
  try {
    // Use Screen Orientation API to lock to landscape
    if (html.window.screen != null && 
        html.window.screen?.orientation != null) {
      await html.window.screen!.orientation!.lock('landscape');
    }
  } catch (e) {
    // Screen Orientation API may not be supported or may require user gesture
    // Silently fail - orientation locking is optional
  }
}

Future<void> unlockScreenOrientation() async {
  try {
    if (html.window.screen != null && 
        html.window.screen?.orientation != null) {
      html.window.screen!.orientation!.unlock();
    }
  } catch (e) {
    // Silently fail
  }
}



