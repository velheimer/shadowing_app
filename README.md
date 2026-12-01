# Shadowing

A native SwiftUI app for practicing speech on iPhone and iPad. Requires iOS 17 or later and Xcode 26 or later. No external packages, account, or server is needed.

## Run

1. Open `Shadowing.xcodeproj` in Xcode and select the **Shadowing** scheme.
2. Choose an iPhone or iPad simulator and press **⌘R**.

### Run on your iPhone

1. In **Xcode → Settings → Apple Accounts**, add your Apple Account if it is not already listed.
2. Click the blue **Shadowing** project icon in the Project navigator, then select **Shadowing** under **TARGETS**.
3. Open **Signing & Capabilities**, keep **Automatically manage signing** checked, and choose your account in **Team**. A **Personal Team** can be used to test on your own iPhone.
4. Connect and unlock your iPhone. Accept **Trust This Computer** if prompted, then choose the iPhone in Xcode's run destination menu next to the scheme.
5. Enable **Settings → Privacy & Security → Developer Mode** on the iPhone if Xcode requests it. Complete the restart and confirmation, then press **⌘R** in Xcode.

The error **Signing for "Shadowing" requires a development team** means the app target has no team selected. Choose your team in step 3. If you run the unit tests on your iPhone, choose the same team for the **ShadowingTests** target as well.

See [Apple's device and signing setup guide](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices).

## Practice

1. **Import audio** from Files. MP3, M4A, and WAV are supported. An independent copy is saved in the app's library.
2. **Add a transcript** by typing, pasting, or importing a `.txt` file, then tap **Save**.
3. **Listen** at 0.5×, 0.75×, 1×, 1.25×, 1.5×, or 2× speed. Use the timeline, ten-second skips, and repeat control to practice a passage.
4. **Record your voice**. Enable “Play reference while recording” to speak along with the original from its current position. Headphones help keep the reference out of the microphone.
5. Tap **Stop & save take**, then listen to your recordings. Switch between **Reference** and **Your voice** to compare them. Each take can be shared as an M4A file or deleted.

Open the library with the stack icon to switch sessions. Touch and hold a session to rename it, or swipe to delete it. Each session keeps its own transcript and recordings.

Playback and recording run in the foreground. Locking the device, backgrounding the app, an audio interruption, or disconnecting headphones pauses playback and saves any playable recording in progress. Returning to the app leaves playback paused until you start it again.

## Storage and audio

Imported audio, M4A voice recordings, and the JSON library live in the app's Application Support directory. Metadata writes are atomic. Imports use security-scoped access and keep the original file untouched. A failed recording metadata write leaves the take available in memory with a **Retry saving** action. Playback speed and the reference-recording preference persist between launches.

The microphone permission is requested when recording starts, using [Apple's recording permission API](https://developer.apple.com/documentation/avfaudio/avaudioapplication/requestrecordpermission(completionhandler:)). Playback speed uses [`AVAudioPlayer.enableRate`](https://developer.apple.com/documentation/avfaudio/avaudioplayer/enablerate) and `rate`.

## Verify

Run **⌘U** in Xcode to run the unit tests, or run the Foundation-only test package with `swift test` when full Xcode is selected.

The verification script also supports this machine's CommandLineTools selection:

```sh
bash Scripts/verify.sh
```

It runs storage and playback-boundary tests, checks all app sources against the iOS SDK with warnings treated as errors, and validates the project and Info.plist. Its build and compiler caches stay in the system temporary directory.

Simulator and device checks to complete in Xcode:

- Import an MP3, add a transcript, and relaunch to confirm persistence.
- Change playback speed while listening; seek, skip, and repeat.
- Allow microphone access, record with headphones, save, replay, and share a take.
- Deny microphone permission and use **Open Settings** to enable it.
- Background the app during recording and verify the take was saved.

The app icon can be regenerated with `swift Scripts/generate_icon.swift`.

## Web app

The browser version lives in `web/` and requires no build or external packages.

```sh
python3 -m http.server 8080 --directory web
```

Open http://localhost:8080. Import audio, edit and save a transcript, change playback speed, repeat, record alongside the reference, and replay or download takes. Sessions, audio and recordings are stored in IndexedDB in the current browser. The Swift version remains available independently; its existing library is not automatically migrated.

Microphone recording requires localhost or HTTPS and a browser supporting MediaRecorder. The browser chooses its supported recording format (typically WebM or MP4); downloads preserve that format. Backgrounding pauses playback and stops recording. Keep the page open until the saved message appears. Browser data clearing removes the library; download recordings you want to keep. Private browsing and storage limits may prevent persistence.

Validation: `node --check web/app.js`. Manual browser checks: import playable and invalid audio, reload to check persistence, save/import transcript, seek/speed/repeat, grant/deny microphone, record with/without reference, replay/download/delete takes, rename/delete sessions, and check mobile layout. Actual microphone/device behavior must be verified in a browser.

### YouTube practice

Paste a YouTube watch, share, Shorts or live-video link to save a video session. The embedded player offers captions when available; use its controls for playback and speed. Transcripts can be pasted and saved manually. Record your microphone while watching, then switch to your voice to compare. No captions are downloaded or analyzed. Embedded video contacts YouTube; recordings stay in IndexedDB. Use HTTPS or localhost, not file URLs. Some videos prohibit embedding. Mobile browsers may require pressing play inside the video after recording starts.

### Deploy to Cloudflare Pages

Pushing changes under `web/` to `main` runs `.github/workflows/deploy-web.yml`, which checks the JavaScript and deploys `web/` with Wrangler. It can also be started manually from the Actions tab. Required repository settings:

- Secret `CLOUDFLARE_API_TOKEN`: an API token with **Account → Cloudflare Pages → Edit**.
- Secret `CLOUDFLARE_ACCOUNT_ID`: your Cloudflare account ID.
- Variable `CLOUDFLARE_PAGES_PROJECT` (optional): the Pages project name, `shadowing` by default.

To deploy from this machine instead, run `npx wrangler login` once, then `bash Scripts/deploy_web.sh [project-name]`.
