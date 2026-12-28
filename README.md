# DriveTube 1.0 — iPhone and CarPlay compatibility prototype

**Device profile:** iOS 26, wired CarPlay, Maruti Suzuki S-Cross 2019 (assumed).
**Purpose:** personal use; video viewing only while safely parked.

## What works by design

- Native iPhone SwiftUI app; no external package dependencies.
- Add a YouTube video link or ID to a persistent, manually named queue.
- Previous and Next buttons move through the queue. The official YouTube embedded player provides play/pause, progress and fullscreen when allowed.
- Some videos cannot be embedded or may require opening the official YouTube app; this is expected.
- Import personal video files, or add an authorized HTTPS direct media URL (MP4, MOV, M4V or HLS).
- Native AVPlayer offers previous/next, play/pause, an AirPlay route picker and native media remote commands for supported devices.
- A separate entitlement-gated **DriveTube CarPlay Test** scheme can display a compatibility template and Previous/Next controls for an already active native external video route. It is a testing scaffold, not verified in a vehicle. It cannot play YouTube content on the CarPlay screen.

## Important limitation

This is **not a working YouTube-on-CarPlay installation for your 2019 S-Cross**. The standard iPhone scheme does not show on the CarPlay home screen. CarPlay video requires supported car hardware, compatible OS/SDK and an Apple-approved CarPlay video entitlement. Even with personal installation, signing restrictions remain. YouTube's official embedded player does not supply a direct AVPlayer stream to hand off to CarPlay. This project does not extract video data or bypass playback, ads, signing or driving restrictions. A successful iPhone install does not imply video playback will work in the car.

This project has been structurally checked on Linux, **not compiled in Xcode or tested on an iPhone, CarPlay simulator, or the vehicle**. It is source code, not a signed IPA. An Xcode/macOS build and real-world validation are the next steps.

## Install and run (iPhone application)

1. On a Mac, install Xcode with the iOS 26 SDK.
2. Unzip the archive. Double-click `DriveTube.xcodeproj`.
3. Choose the **DriveTube** scheme (not the CarPlay Test scheme).
4. Select the DriveTube target > Signing & Capabilities. Select your Apple development team. Change the bundle identifier to a unique identifier you own if required.
5. Connect your unlocked iPhone by USB, trust the Mac and enable Developer Mode if Xcode requests it.
6. Choose your iPhone as the destination. Press Run (Cmd+R).
7. Add one or more YouTube links using the Add button. Tap a queue row and the embedded player's Play button. Try Previous and Next. To play your own videos, switch to My Videos and import a file.
8. For a parked video-route test, connect the car, select a personal video, then tap the AirPlay button. Only select the car if it is offered as a video route. Do not watch while driving.

A free Apple account may be enough for standard personal device testing, subject to Apple's signing requirements; it does not grant the CarPlay entitlement. No App Store release is needed to test the regular phone app.

## Optional CarPlay developer experiment

1. First request the CarPlay video entitlement from Apple: https://developer.apple.com/contact/carplay/
2. Once approved, generate a provisioning profile that contains the approved entitlement; select the correct team and bundle ID. Do not select this scheme before obtaining the entitlement.
3. Choose the **DriveTube CarPlay Test** scheme. It uses `Resources/Info-CarPlay.plist` and `Resources/DriveTube-CarPlay.entitlements`; the regular scheme does not.
4. Run on the CarPlay simulator if available in your Xcode version, or on your compatible supported vehicle while parked. The test template displays entries and Previous/Next controls. The controls act only when AVPlayer reports an existing external route. This package does not implement Apple's newer system-native video presentation integration or certify that your host supports video.
5. If the icon does not appear, stop and verify signing, entitlement, OS and hardware support. Do not attempt to bypass restrictions. If the S-Cross cannot expose a video route, a custom iOS app alone cannot add that capability.

Apple references:
- https://developer.apple.com/carplay/
- https://developer.apple.com/documentation/carplay/preparing-your-ios-app-for-carplay-development
- https://developer.apple.com/documentation/carplay/integrating-your-video-app-with-carplay

Google references:
- https://developers.google.com/youtube/iframe_api_reference
- https://developers.google.com/youtube/terms/required-minimum-functionality
- https://developers.google.com/youtube/terms/developer-policies-guide

## Validation checklist

- [ ] Build and run the regular DriveTube scheme on iOS 26 in Xcode.
- [ ] Add two supported YouTube videos; verify Previous/Next boundaries and queue persistence after relaunch.
- [ ] Verify player stops when switching tabs or backgrounding the app.
- [ ] Import two videos that you own; verify native playback, Previous/Next and deletion.
- [ ] With the car parked, verify that a supported video route appears in AirPlay. Do not infer support from wired CarPlay alone.
- [ ] If Apple approval and a compatible system are available, run the optional test scheme, confirm controls and check actual playback behavior.

No YouTube API key, account password, or third-party library is embedded. The app does not download or cache YouTube media. YouTube controls and ads are retained. The queue saves locally on the device.
