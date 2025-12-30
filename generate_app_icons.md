# App Icon Generation Guide

To replace the default Flutter app icon with your CACI logo, you need to create different sized versions of your logo for Android.

## Required Sizes for Android:

1. **mipmap-mdpi**: 48x48 pixels
2. **mipmap-hdpi**: 72x72 pixels  
3. **mipmap-xhdpi**: 96x96 pixels
4. **mipmap-xxhdpi**: 144x144 pixels
5. **mipmap-xxxhdpi**: 192x192 pixels

## Steps:

1. **Open your `assets/images/caci_logo.jpg` in an image editor**
2. **Resize and save as PNG for each size:**
   - Create 48x48px version → save as `ic_launcher.png` in `android/app/src/main/res/mipmap-mdpi/`
   - Create 72x72px version → save as `ic_launcher.png` in `android/app/src/main/res/mipmap-hdpi/`
   - Create 96x96px version → save as `ic_launcher.png` in `android/app/src/main/res/mipmap-xhdpi/`
   - Create 144x144px version → save as `ic_launcher.png` in `android/app/src/main/res/mipmap-xxhdpi/`
   - Create 192x192px version → save as `ic_launcher.png` in `android/app/src/main/res/mipmap-xxxhdpi/`

3. **Make sure the background is transparent or matches your app theme**
4. **Rebuild the app**: `flutter clean && flutter run`

## Alternative: Use Flutter Launcher Icons Package

You can also use the `flutter_launcher_icons` package to automatically generate all sizes from one image.

Add to `pubspec.yaml`:
```yaml
dev_dependencies:
  flutter_launcher_icons: ^0.13.1

flutter_launcher_icons:
  android: true
  image_path: "assets/images/caci_logo.jpg"
  min_sdk_android: 21
```

Then run: `flutter pub get && flutter pub run flutter_launcher_icons:main`

