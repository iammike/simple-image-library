# App Store listing

`metadata/` holds the text entered in App Store Connect for the current version:
the description, the What's New text, and the notes for App Review. `screenshots/`
holds one folder per required display size.

The screenshots are captured by the `AppStoreScreenshots` UI test, from a fresh
install on a simulator with its built-in sample photos, with the status bar
overridden to 9:41 (`xcrun simctl status_bar <udid> override --time 9:41 ...`).
The test runs only with `SCREENSHOTS=1` in its environment; `xcodebuild test`
does not forward shell env vars to the simulator process, so inject it into a
generated `.xctestrun` instead:
`xcodebuild build-for-testing` → `PlistBuddy -c "Add :Simple\ Photo\ ViewerUITests:EnvironmentVariables:SCREENSHOTS string 1" <xctestrun>`
→ `xcodebuild test-without-building -xctestrun <file> -destination ...`.
Album colours come in through `ALBUM_SETTINGS_HEX`; see the file's header.

As of 2.1, iOS 27.x simulators present the Photos permission alert in a form
`SystemAlerts.swift`'s SpringBoard-alert lookup doesn't find (it waits out its
timeout and the capture run fails before ever reaching "Welcome to LE Viewer");
use an iOS 26.4 simulator instead until that helper is updated for the newer
alert. iPad captures also come back portrait-rotated with no orientation EXIF
tag (ImageMagick isn't installed here), so no simple `-auto-orient` worked;
`sips --rotate -90` on each file matched the previous landscape captures. It
leaves an EXIF orientation of 8 behind, though, which App Store Connect honors
and shows sideways: strip the `eXIf` and text chunks before uploading. Export
attachments from the result bundle with
`xcrun xcresulttool export attachments --path <result bundle> --output-path <dir>`.

`iphone-duo-closed-portrait/` and `iphone-duo-open-landscape/` are new for 2.1,
captured manually (not through the UI test, which isn't hinge-aware) via
Quern's `set_hinge` (`pose: closed` / `pose: open`) and `take_screenshot` after
walking onboarding by hand. Both folders go in App Store Connect's single
"iPhone Duo" slot, in this order: closed 01, open 01, open 02, closed 02,
closed 03, open 03.

`screenshots/header-search-results/` holds the App Store header and search
images and `draw.py`, which generates both (its comments record the area that
stays clear of the store's buttons). `icon/icon.html` is the source of the app
icon: render it at 1024x1024. The app uses it twice, square and opaque in
`AppIcon.appiconset`, and with rounded transparent corners in `Logo.imageset`.
