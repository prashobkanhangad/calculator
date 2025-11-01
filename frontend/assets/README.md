# Assets Directory

This directory contains all static assets used in the Flutter application.

## Structure

```
assets/
├── images/      # Image files (PNG, JPG, SVG, etc.)
├── icons/       # Icon files
└── fonts/       # Custom font files (TTF, OTF)
```

## Usage

### Adding Images

1. Place your image files in the `assets/images/` directory
2. Reference them in your Flutter code:
```dart
Image.asset('assets/images/your_image.png')
```

### Adding Icons

1. Place your icon files in the `assets/icons/` directory
2. Reference them in your Flutter code:
```dart
Image.asset('assets/icons/your_icon.png')
```

### Adding Custom Fonts

1. Place your font files in the `assets/fonts/` directory
2. Update `pubspec.yaml` to register the fonts:
```yaml
flutter:
  fonts:
    - family: YourFontName
      fonts:
        - asset: assets/fonts/YourFont-Regular.ttf
        - asset: assets/fonts/YourFont-Bold.ttf
          weight: 700
```
3. Use the font in your Flutter code:
```dart
Text(
  'Your Text',
  style: TextStyle(fontFamily: 'YourFontName'),
)
```

## Notes

- All asset directories are already configured in `pubspec.yaml`
- After adding new assets, run `flutter pub get` to ensure they're recognized
- Use appropriate image formats (PNG for transparency, JPG for photos, SVG for vectors)
- Consider using different resolutions (1x, 2x, 3x) for better display on various devices

