# Capi visual identity

Capi uses a continuous **S-shaped path** with a northeast-pointing compass
waypoint. The path represents personal routines and reflection; the waypoint
represents calm, user-controlled orientation. The symbol intentionally avoids
diagnostic crosses, clinical imagery, and emergency-service cues.

## Palette

- Deep teal: `#216E61`
- Dark teal: `#0D4E47`
- Mint: `#9DDCCF`
- Warm waypoint: `#F3C969`
- Soft surface: `#E5F2EE`
- Off-white: `#F7FAF7`

The editable SVG masters live in `source/`. Raster exports are deterministic
resizes of those masters and should not be edited individually.

## Export map

- `images/app_icon_master.png`: 1024 px full-bleed source for platform icons.
- `images/capi_mark.png`: reusable in-app brand mark with transparency.
- `images/onboarding_hero.png`: onboarding illustration with no embedded copy.
- `ios/Runner/Assets.xcassets/AppIcon.appiconset/`: iPhone, iPad, and App Store icons.
- `ios/Runner/Assets.xcassets/LaunchImage.imageset/`: centered native launch mark.
- `android/app/src/main/res/mipmap-*/`: legacy launcher and launch assets.
- `android/app/src/main/res/mipmap-anydpi-v26/` and `mipmap-anydpi-v33/`:
  adaptive, round, and themed icons.

App icons are intentionally exported without an alpha channel. The adaptive
Android foreground keeps the symbol inside the platform safe zone.
