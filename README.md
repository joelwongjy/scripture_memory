# Scripture Memory

Memorize Bible verses a few minutes a day. The app shows each verse again just before you'd forget it.

<table>
  <tr>
    <td><img src="docs/screenshots/appstore-2.0.0/01-home.png" alt="Memorize Scripture" width="200" /></td>
    <td><img src="docs/screenshots/appstore-2.0.0/02-packs.png" alt="Read every card" width="200" /></td>
    <td><img src="docs/screenshots/appstore-2.0.0/03-review.png" alt="Review every day" width="200" /></td>
    <td><img src="docs/screenshots/appstore-2.0.0/05-verse-draw.png" alt="Test each other" width="200" /></td>
  </tr>
</table>

## What you get

- **487 verses in 15 packs** from The Navigators: Topical Memory System (TMS 60 and TMS 180), Design for Discipleship, and 5 Assurances.
- **A daily review** that picks which verses are due. Rate each one Again, Hard, Good or Easy, like Anki.
- **Flashcards** for practice without typing. Choose Flashcards in Settings under Study. Tap a card to reveal the verse and tap again to hide it. In Daily Review you can rate yourself before or after checking the answer. A badge at the top right of each card shows when you last practised or reviewed it. Only ratings change the review schedule.
- **Typing and voice practice.** Type initials, full words or the whole verse, or say it out loud.
- **A quick memory check.** Tap a pack card to open its reference. Tap the expanded card to reveal the verse, tap again to hide it, and swipe to return to the list. Long-press a card in the pack list to practise that verse or change its learnt status.
- **On Your Own (OYO) packs.** In Packs, tap + and choose New Pack, or choose Add Verse to start with a verse. Paste a passage with its reference and translation from your Bible app, check the fields and tap Add. Saving your first verse creates an OYO pack if you have no personal packs. Long-press your pack to edit or delete it.
- **Anki import and export.** Choose which scripture decks to import from an `.apkg` file and whether to carry over supported review schedules. Keep the original file for Anki-specific features and full history.
- **Search** any verse by reference or words.
- **NIV 1984**, or NIV 2011 for TMS 60.
- **Streaks, reminders and home-screen widgets.**
- **iCloud sync**, with no account.

## Privacy

The app works without an account or ads. Anonymous usage reporting through [TelemetryDeck](https://telemetrydeck.com) is on by default. Events include screen visits and study session summaries. They exclude verse text, personal pack names and search terms. You can turn reporting off in Settings › Privacy › Share Anonymous Usage.

## Build it yourself

Needs Xcode 27 and iOS 17 or later.

```bash
git clone https://github.com/joelwongjy/scripture_memory.git
open scripture_memory/"Scripture Memory.xcodeproj"
```

Run the **Scripture Memory** scheme. To run on a device, set your own team under *Signing & Capabilities*. `swift test` runs the scheduling and diffing tests without Xcode.

## Android

The Android app is native Kotlin and Jetpack Compose, in `android/`. It has the same features, scheduling and verses as iOS. Progress backs up with your Google account instead of iCloud. It needs JDK 17 and the Android SDK.

```bash
cd android
./gradlew :app:assembleDebug
```

`android/PORTING.md` explains how the two apps stay in step, and `RELEASING.md` covers shipping both.

## License

The code is MIT ([LICENSE](LICENSE)). The Android app bundles Inter, Belleza, Quattrocento Sans and Tinos under their open font licences, and Phosphor icons under MIT. Scripture text (NIV) and The Navigators' material belong to their copyright holders. This is an independent project, not affiliated with or endorsed by The Navigators.
