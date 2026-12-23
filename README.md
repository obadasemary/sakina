# Sakina (سكينة)

Sakina is a free, open-source macOS app that turns the MacBook notch into a calm, useful space, with music controls, calendar and reminders, a file shelf and system HUDs. Prayer times are planned.

Sakina is in early development and has no published release yet.

## Requirements

- macOS 14 Sonoma or later
- Xcode 26.3 or later to build from source

## Building from source

```bash
git clone https://github.com/obadasemary/sakina.git
cd sakina
xcodebuild -project boringNotch.xcodeproj -scheme boringNotch -configuration Debug -destination 'platform=macOS' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build
```

The app is built at `build/dd/Build/Products/Debug/Sakina.app`.

## Based on Boring Notch

Sakina is a fork of [Boring Notch](https://github.com/TheBoredTeam/boring.notch) by TheBoredTeam and its contributors. Most of the app is their work.

## License

Sakina is licensed under [GPL-3.0](LICENSE). Third-party licenses are listed in [THIRD_PARTY_LICENSES](THIRD_PARTY_LICENSES).
