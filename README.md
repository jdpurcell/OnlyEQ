<p align="center">
  <img src="docs/screenshots/popover.png" width="460" alt="OnlyEQ menu bar popover">
</p>

# OnlyEQ

System-wide parametric EQ for macOS. Lives in the menu bar. No virtual audio drivers.

This fork of [zollans/OnlyEQ](https://github.com/zollans/OnlyEQ) removes the automatic updater and adds a GitHub Actions workflow for Developer ID-signed, notarized DMGs.

OnlyEQ captures the system output mix using Core Audio process taps, applies parametric EQ, and plays the result through your current output device. It supports separate settings for built-in speakers, headphones, and other outputs without installing a driver.

## Install

Requires **macOS 14.4 or newer**, on Apple Silicon or Intel.

### Signed DMG

Run the repository's **Release** workflow after configuring its signing secrets, then download the DMG artifact from the completed run. Open the DMG and drag OnlyEQ into Applications. The workflow signs and notarizes both the app and the DMG; it does not publish a GitHub Release. See [Building a signed release](RELEASING.md).

### Build from source

From a checkout of this repository, with compatible Xcode Command Line Tools or full Xcode installed:

```sh
bash scripts/build-app.sh
cp -R build/OnlyEQ.app /Applications/
```

Local builds are ad-hoc signed by default. Developer ID signing and notarized packaging are optional; see [release instructions](RELEASING.md), including the SDK workaround for Command Line Tools installations missing the macOS 27 SwiftUI macro plugin.

On first launch, allow **System Audio Recording** when prompted. macOS shows a recording indicator while EQ is active. Audio is processed locally, not uploaded.

This fork has **no automatic update checks or installation**. To update, replace the app with a new build.

## What it does

<p align="center">
  <img src="docs/screenshots/editor.png" width="760" alt="OnlyEQ parametric editor">
  <img src="docs/screenshots/editor-channels.png" width="760" alt="OnlyEQ editor with separate left and right bands">
</p>

- Parametric EQ with a draggable curve editor. Peak, shelves, high/low pass, notch, and band pass filters.
- Separate left and right EQ when you need it: switch any band to L or R only, and the curve splits to show each channel. Reads and writes Equalizer APO `Channel:` blocks, so per-channel REW and AutoEq exports load as-is.
- Exports the current preset as Equalizer APO / AutoEq text or OnlyEQ JSON.
- Imports every headphone EQ format I could find: AutoEq, Equalizer APO, peqdb, Wavelet/GraphicEQ, Poweramp, OPRA, Peace, REW, eqMac. Drop a file, paste text, or search the peqdb and AutoEq databases from inside the app.
- Per-device profiles. Your headphone preset kicks in when the headphones connect; your speakers keep theirs.
- Volume boost up to 200%, automatic preamp so boosted EQ doesn't clip, a limiter as a safety net, A/B compare, one-click bypass.
- An exclude list for apps that handle their own audio (DAWs, Zoom).
- Global hotkeys for toggling EQ and cycling output devices. Launch at login. That's it — one popover, one editor window, one settings window.

<p align="center">
  <img src="docs/screenshots/import.png" width="620" alt="OnlyEQ import sheet">
</p>

## How it works

A muted global process tap silences the original system output; the tap and the real output device get wrapped in a private aggregate device; an IO callback reads the tapped audio, runs it through RBJ cookbook biquads (plus preamp and a stereo-linked limiter), and writes it to the device. Filter coefficients are prepared off the audio thread. The render callback adopts pending changes using a nonblocking try-lock; if an update is busy, it keeps the previous settings for that buffer.

Process taps avoid installing and maintaining a separate virtual audio driver. They still add capture/playback latency and can interact with low-level routing in pro-audio apps; use the exclude list for apps that should bypass processing.

When no non-excluded app has a running output stream for about 20 seconds, OnlyEQ releases its audio tap and output device. Playback restarts the EQ; the first fraction of a second may play without EQ. Apps that keep silent output streams open can prevent idle release. Outputs without hardware volume control stay active so unprocessed playback cannot bypass OnlyEQ's software volume setting.

`defaults write com.onlyeq.app idleReleaseSeconds -float N` changes the idle delay; use `0` to disable idle release, then restart OnlyEQ.

## Development

Plain SwiftPM with no Xcode project or external package dependencies:

```sh
swift run OnlyEQ --test               # self-test suite (importer + DSP)
swift run OnlyEQ --engine-probe       # headless engine check, prints JSON
swift run OnlyEQ --editor-probe       # 15-second editor UI profiling run
swift run OnlyEQ --profile-suggestion-probe # previews Bluetooth profile discovery
swift run OnlyEQ --menu-panel-probe    # previews the arrowless menu panel
swift run OnlyEQ --screenshots out/   # renders the README screenshots
./scripts/build-app.sh release        # universal binary release build
```

Tests run inside the binary because the Command Line Tools don't ship XCTest. Diagnostics land in `~/Library/Logs/OnlyEQ.log`. See [RELEASING.md](RELEASING.md) for signing, notarization, and workflow setup.

## Credits

OnlyEQ stands on a lot of other people's work, and it's only fair to say what came from where:

- [SoundMax](https://github.com/snap-sites/SoundMax) (and the [SoundMaxx](https://github.com/brimell/SoundMaxx) fork) was the direct inspiration — a native menu bar EQ for the Mac. OnlyEQ started as "that, but without the BlackHole dependency."
- The feature set borrows liberally from the apps that got these things right first: [eqMac](https://eqmac.app) (in-app AutoEq browsing), [SoundSource](https://rogueamoeba.com/soundsource/) (quick device switching, per-device behavior), and [FineTune](https://github.com/ronitsingh10/FineTune) (the per-app exclude list as the escape hatch for DAWs).
- Headphone correction data comes from [AutoEq](https://github.com/jaakkopasanen/AutoEq) by Jaakko Pasanen and from [peqdb.com](https://peqdb.com) — the in-app browser fetches straight from both. The presets themselves build on measurements by oratory1990 and the many reviewers whose data those databases aggregate. None of that data is mine; it belongs to those projects and people.
- The filter math is Robert Bristow-Johnson's [Audio EQ Cookbook](https://www.w3.org/TR/audio-eq-cookbook/), used by basically every parametric EQ in existence.
- The capture approach uses Apple's Core Audio process tap API; [AudioCap](https://github.com/insidegui/AudioCap) by Guilherme Rambo was the best public documentation of how it fits together.
- Import formats were reverse-engineered from public exports and docs of [Equalizer APO](https://sourceforge.net/projects/equalizerapo/), [Wavelet](https://pittvandewitt.github.io/Wavelet/), Poweramp, [Peace](https://sourceforge.net/projects/peace-equalizer-apo-extension/), [REW](https://www.roomeqwizard.com), the [OPRA project](https://github.com/opra-project/OPRA), and eqMac.

## License

Public domain, under [The Unlicense](LICENSE). Do whatever you want with it — no attribution required.
