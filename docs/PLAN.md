# Plan: Mobile Legends counter-pick app

## What it does
During the draft you tap a floating bubble. The app takes a screenshot of the draft screen and sends it to the Gemini model you chose. Within about 5 seconds a card shows:
- the **enemy and ally heroes it read**, and the **lane it thinks you're playing**. You can tap any of these to correct them.
- the **top 3 counter picks for your lane**, each with a one-line reason
- how long the answer took, so you can compare models

If you correct a hero or the lane, the app asks Gemini again with the corrected list only (no screenshot), which is quicker.

## Decisions
| Topic | Decision |
|---|---|
| Platform | Flutter. Android first with the bubble; iPhone later as a normal screen |
| Reading the draft | Automatic, from a screenshot |
| Who picks counters | Gemini, in one step from the screenshot. Statistics or a mix comes later. |
| What it considers | Enemy picks, your team's roles, your lane (guessed by the AI) |
| Hero list in the prompt | None for now; a hero lookup tool may come later |
| Model | You choose in Settings and test models yourself |
| Gemini key | You paste it in Settings; the phone keeps it in its encrypted storage |
| Server | None. The phone calls Gemini directly. |
| Speed | Aim for about 5 seconds; a little more is OK at first |
| Code | **Public** GitHub repository `itsApurba/mlbb-counter-pick` |
| Writing and testing | On your OCI server |
| Building the app | GitHub Actions (free for public repositories) |
| Installing | Download the app file (APK) from the repository's Releases page on your phone |
| Account | Your choice; the app doesn't care |

## Screens
1. **Settings:** Gemini key, model picker (Gemini models you can switch between), and a button to grant the two Android permissions.
2. **Bubble:** floats over the game. One tap captures the draft.
3. **Answer card:** the heroes it read, your lane, 3 picks with reasons, and the time taken. Tap a hero to correct it (type a name, with suggestions), or close the card.

## Android permissions you'll grant
- **Display over other apps:** for the bubble. Granted once.
- **Screen capture:** Android shows a "start recording or casting?" prompt. Android 14 and newer asks again each time the bubble is started, which is usually once per gaming session. A small notification stays visible while the bubble is running, because Android requires it.

## Tools and libraries, and why each one
- **Flutter:** Google's toolkit for one codebase on Android and iPhone.
- **flutter_overlay_window:** an add-on that draws the floating bubble over other apps.
- **A small piece of our own Android code (Kotlin)** for the screenshot. There's no well-maintained add-on for this, and the code is short.
- **flutter_secure_storage:** keeps your Gemini key in the phone's encrypted storage.
- **shared_preferences:** remembers simple settings like the chosen model.
- **http:** sends the screenshot to Gemini. We call Gemini's web address directly rather than adding Google's larger AI library.
- **A plain list of hero names inside the app,** only for suggestions as you type corrections. It's never sent to the AI. No hero pictures are included, which avoids copyright issues when you publish.

Nothing is installed globally on your OCI server: Flutter goes in a folder inside the project workspace. I'll check with you before adding anything not on this list.

## Because the repository is public
- Anyone can see the code and the prompt. Your Gemini key is **never** in the code; it lives only on your phone.
- Anyone can download the app file from Releases. That's harmless, because they'd need their own Gemini key.
- **Signing key:** Android only installs an update over an old version if both are signed with the same key. I'll make one signing key, store it as a secret in the repository's settings (secrets stay hidden even in a public repository) and give you a backup copy. If it's lost, you'd have to uninstall and reinstall the app.

## Build steps (each one ends in an app you can install)
1. **Setup:** repository, empty Flutter app, Settings screen (key and model) and automatic build to Releases. **Check:** you install it and save your key.
2. **Bubble and screenshot:** tapping the bubble captures the draft screen. **Check:** the card shows the screenshot was taken.
3. **Gemini answer:** the card shows the heroes it read, your lane, 3 picks, reasons and the time taken. **Check:** you try it in real drafts with different models.
4. **Corrections:** tap a hero or your lane to fix it, and the suggestions refresh.

You test each step on your phone before the next one starts.

## Later, not now
Statistics-based picks or a mix of statistics and AI; your own hero pool; bans; a hero lookup tool for the AI; an iPhone version; publishing on the Play Store.
