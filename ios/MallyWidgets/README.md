# Mally home-screen widgets (iPhone)

The Swift code is here; the widget **target** has to be added once in Xcode on a Mac (a target can't be added safely
by hand-editing `project.pbxproj`). Written on Windows: not built or run yet — expect small fixes on the first build.

1. Open `ios/Runner.xcworkspace` in Xcode.
2. File → New → Target… → **Widget Extension**. Product name `MallyWidgets`, bundle id `app.mali.mally.MallyWidgets`,
   untick "Include Live Activity" and "Include Configuration App Intent". When asked to activate the scheme: Cancel.
3. Delete the files Xcode generated in the new `MallyWidgets` group (keep the target) and add the files of this folder
   to it: `MallyWidgets.swift`, `Info.plist` (set it as the target's Info.plist), `MallyWidgets.entitlements` (Build
   Settings → Code Signing Entitlements).
4. Deployment target of `MallyWidgets`: iOS 15.0 (the buttons inside the widget need iOS 17 to open the right page;
   on older phones a tap opens the app).
5. Signing & Capabilities → **App Groups** → `group.app.mali.mally` on **both** Runner and MallyWidgets (Runner's
   entitlements already list it). Register the group in the Apple Developer account if Xcode asks.
6. Build and run; long-press the home screen → + → «مالي».

How it works: the app (lib/core/widgets/home_widgets.dart → packages/mally_widgets) writes the texts to show into the
App Group and reloads the widgets; a tap opens `mally-widget://…` (the URL scheme in Runner/Info.plist), which the
plugin receives as a scene delegate (`addSceneDelegate`).
