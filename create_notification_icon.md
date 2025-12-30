# Notification Icon Setup

The notifications are already configured to use `@mipmap/ic_launcher`, which should now show your CACI logo since we just generated the new app icons.

## Current Status:
- ✅ App icon: Uses your CACI logo
- ✅ Notification icon: References `@mipmap/ic_launcher` (your CACI logo)
- ✅ Large notification icon: Uses `@mipmap/ic_launcher` (your CACI logo)

## If you want a specific notification icon:

1. Create a white/transparent version of your CACI logo
2. Save it as `ic_notification.png` in these folders:
   - `android/app/src/main/res/drawable-mdpi/ic_notification.png` (24x24)
   - `android/app/src/main/res/drawable-hdpi/ic_notification.png` (36x36)
   - `android/app/src/main/res/drawable-xhdpi/ic_notification.png` (48x48)
   - `android/app/src/main/res/drawable-xxhdpi/ic_notification.png` (72x72)
   - `android/app/src/main/res/drawable-xxxhdpi/ic_notification.png` (96x96)

3. Then update the notification code to use:
   ```dart
   icon: '@drawable/ic_notification',
   ```

## Current Setup (Recommended):
The current setup using `@mipmap/ic_launcher` should work perfectly and show your CACI logo in notifications.

