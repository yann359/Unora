<img src="ios/MusicDL/Assets.xcassets/UnoraIcon.appiconset/Unora-Default.png" width="84" alt="Unora icon">

# Unora

**Music without boundaries.**

An independently maintained, open-source music client for iPhone. Explore playlists returned by music providers, search for songs, albums and playlists, and collect music from several sources in your own library.

[中文](README.md) · [Latest stable download](https://github.com/yann359/Unora/releases/latest) · [Release history](https://github.com/yann359/Unora/releases) · [Project status](PROJECT_STATUS.md)

## Screenshots

<p>
  <img src="docs/brand/screenshots/search.png" width="240" alt="Search">
  <img src="docs/brand/screenshots/library.png" width="240" alt="Library">
  <img src="docs/brand/screenshots/profile.png" width="240" alt="Profile">
  <img src="docs/brand/screenshots/player-dark.png" width="240" alt="Dark player">
</p>

Unora 1.0.0 · Build 102 on an iPhone 17 Pro Max simulator. See the [simulator report](https://github.com/yann359/Unora/actions/runs/46599756049) for additional views. The dark player screenshot uses test artwork and a fictional track.

## Install

Download the release IPA, verify its SHA-256 and use SideStore or a compatible personal-signing tool to sign and install it. New packages use `Unora-vVERSION-BuildNUMBER.ipa`. Back up your library before upgrading and use the same signing identity as the previous install. Requires iOS 18 or later. Matching source and third-party license texts accompany the IPA.

## Listen and organize

Browse live recommendations, search across 13 online providers plus local files, manage playlists, import tracks, read lyrics and control playback through the system media session. Availability varies by provider, account and region. The project keeps its previous app identifier, callback schemes and storage keys for compatibility.

## Build

Install Xcode 26+, the iPhoneOS SDK, XcodeGen, Go 1.26.1 and Python 3 on macOS. Run `bash ios/scripts/package.sh` from the repository root. The native app uses SwiftUI, a Go bridge and SQLite. The repository also includes the original web, CLI, Android and desktop implementations. Releases are created by the iOS workflow for `ios-*` tags after the simulator checks pass.

Derived from guohuiyuan/go-music-dl and the previous native iOS client. Distributed under [GNU AGPL v3](LICENSE). Music, artwork, lyrics and service access retain their respective rights. See [third-party notices](THIRD_PARTY_NOTICES.md) and [security reporting](SECURITY.md).
