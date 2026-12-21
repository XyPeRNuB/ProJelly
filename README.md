<h1>
  <img src="assets/jellylab/logo.png" alt="" height="28" style="vertical-align: middle;" />
  JellyLabPlezy
</h1>

A personal build of [Plezy](https://github.com/edde746/plezy), the Plex, Jellyfin and Emby client, dressed in the
[JellyLab](https://github.com/XyPeRNuB/JellyLab) look. Everything Plezy does stays: direct play through mpv (HEVC,
10-bit, HDR, Dolby Vision, lossless audio), downloads, Watch Together, trackers, Live TV, Seerr, gamepad and TV
navigation.

**What JellyLab adds**

- **JellyLab theme, the default:** near-black with the JellyLab crimson and the Inter typeface. Plezy's other themes
  are all still in Settings → Appearance → Theme.
- **Spotlight** at the top of Home: the 12 newest additions on your Jellyfin server as wide cards on a 3D wheel. The
  centre card faces you, the neighbours turn away; swipe or drag it (flick to spin), use the arrow keys, or let it turn
  on its own. Ambient light from the art glows behind it. *NEW* on anything added in the last two weeks.
- **Top 10** row: the best-rated series and movies on the server, with large outlined rank numbers.
- Its own name, icon and app ID, so it installs next to Plezy.

Spotlight and Top 10 use the same queries as the JellyLab web theme, so the app and the browser agree. On Plex they
don't show and Home falls back to Plezy's own hero.

## Builds

- **Android:** `flutter build apk --release --split-per-abi --dart-define=SUPPORTER_MODE=unlocked`
- **Windows:** the *JellyLabPlezy build* GitHub Actions workflow (run it by hand, or push a `jlp-v*` tag) produces an
  installer and a portable zip.

`SUPPORTER_MODE=unlocked` is Plezy's own build switch for builds where the theme presets are free (Plezy uses it for
its macOS and Linux builds).

## Credits and licence

JellyLabPlezy is a fork of Plezy by [edde746](https://github.com/edde746) and its contributors, under the
[GPL-3.0](LICENSE) like the original. It is not made or endorsed by the Plezy project. Plezy's own README is in
[README-plezy.md](README-plezy.md). Inter is by The Inter Project Authors, under the SIL Open Font License
(`assets/fonts/inter/OFL.txt`).
