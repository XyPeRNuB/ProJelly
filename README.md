<h1>
  <img src="assets/jellylab/logo.png" alt="" height="30" style="vertical-align: middle;" />
  ProJelly
</h1>

A media client for **Jellyfin** (and Plex and Emby) on Windows and Android, built on
[Plezy](https://github.com/edde746/plezy) and dressed in the [JellyLab](https://github.com/XyPeRNuB/JellyLab) look.
Plezy's player stays: direct play through mpv (HEVC, 10-bit, HDR, Dolby Vision, lossless audio), downloads, Watch
Together, Live TV, Seerr, gamepad and TV navigation.

<p align="center"><img src="assets/jellylab/tv_banner.svg" alt="ProJelly" width="520"></p>

## Download

**[Latest release →](https://github.com/XyPeRNuB/ProJelly/releases/latest)**: Windows installer or portable zip, and Android APKs.
Windows shows a SmartScreen warning because the app isn't code-signed: **More info → Run anyway**.

## What ProJelly adds

- **The JellyLab theme, by default:** near-black with the JellyLab crimson and the Inter typeface. Every Plezy theme and
  the custom theme editor are still in Settings → Appearance → Theme, free.
- **Spotlight** at the top of Home, the same wheel as the JellyLab web theme: the 12 newest additions on your Jellyfin
  server. The centre card faces you with a crimson glow and shows the logo, year, rating, seasons or runtime, genres,
  score and description, with **Watch now** (a film, or a series' next episode), **Favorite** and **More info**. The
  neighbours turn toward you behind it. Drag it and flick to spin, click a side card, use the arrows, the dots, the arrow
  keys or Shift + mouse wheel, or let it turn on its own every 8 seconds (it pauses under the mouse). The badge says
  *Just added* or *New episodes*, and when.
- **Top 10**: the best-rated series and films on the server, with large outlined rank numbers.

Spotlight and Top 10 run the same queries as the JellyLab web theme, so the app and the browser show the same titles.
On a Plex server Home keeps Plezy's own hero.

## What is different from Plezy

ProJelly is a separate app with its own name, icon, app ID (`net.deshipeer.projelly`) and link scheme (`projelly://`),
so it installs next to Plezy. Following [Plezy's rules for forks](TRADEMARKS.md), it doesn't use services the Plezy
project runs, so these are switched off:

- Trakt, MyAnimeList, AniList, Simkl and MDBList sign-in (they use Plezy's app registrations and OAuth proxy)
- Discord Rich Presence (Plezy's Discord application and poster host)
- Uploading logs (Plezy's log server); copying logs still works
- Crash reports, the update check and Plezy's alternate app icons

ProJelly does not update itself, and it is built for Windows x64 and 64-bit Android only.

## Building

- **Android:** `flutter build apk --release --split-per-abi --dart-define=SUPPORTER_MODE=unlocked`
- **Windows:** run the *ProJelly build* GitHub Actions workflow (by hand, or push a `v*` tag to publish a release) for an installer and a
  portable zip, or on Windows: `flutter precache --windows`, `windows\tool\install-patched-engine.ps1`, then
  `flutter build windows --release --dart-define=SUPPORTER_MODE=unlocked` (needs Visual Studio 2022 with C++ and a JDK).

`SUPPORTER_MODE=unlocked` is Plezy's own switch for builds where the theme presets are free. iOS, macOS and Linux
projects are left as they came from Plezy and are not built or maintained here.

## Credits and licence

ProJelly is a fork of Plezy by [edde746](https://github.com/edde746) and its contributors, under the
[GPL-3.0](LICENSE) like the original. It is not made or endorsed by the Plezy project; please don't report ProJelly
problems to Plezy. Plezy's own README is in [README-plezy.md](README-plezy.md). Inter is by The Inter Project Authors,
under the SIL Open Font License (`assets/fonts/inter/OFL.txt`).
