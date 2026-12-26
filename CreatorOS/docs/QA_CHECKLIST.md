# QA checklist (prompt 41)

A manual pass on a real iPhone before every TestFlight build. It covers
what the UI tests can't: real accounts, the network, the camera,
AirPods, the widget, the share sheet and Face ID. It takes about 40
minutes.

**Before you start**

- Install the build you're about to upload, on an iPhone with Apple
  Intelligence turned on (iOS 26 or later). Delete the old copy first, so
  the first run shows.
- Have a test account on creatoros.onl with a few ideas and scripts, plus a
  second account you don't mind deleting.
- Run the UI tests first (the CreatorOSUITests target, on a Simulator).
  They check first run, adding an idea, the room, writing and accepting a
  Writer draft, the stages, opening filming and deleting an account, all on
  sample data.

Tick each line. If one fails, note what you did, what you saw and the
time, and don't ship until it's fixed or you've decided it can wait.

## 1. First run and sign-in

- [ ] The first screen asks "What's your next video about?". Type a title
      and tap Continue: it shows Saved, then moves to the account page.
- [ ] **Email:** Sign In › email and password. You land signed in, and the
      idea you typed is uploaded without a second question.
- [ ] A wrong password says so plainly, and the form keeps what you typed.
- [ ] **Google:** sign out (Settings › account › Sign Out), then Sign In ›
      Continue with Google. The system sheet opens (not a web page inside
      the app), you pick the account, and you're back signed in.
- [ ] **Discord:** the same with Continue with Discord.
- [ ] Cancelling either sheet returns to the sign-in screen with no error.
- [ ] Settings shows your name, email and photo. Home greets you by name.
- [ ] If Sign in with Apple is turned on for this build
      (`signInWithAppleBuildEnabled`): first sign-in, then sign out and sign
      in again. Apple shares the name and email only the first time.

## 2. The work syncs

- [ ] Ideas, scripts and pipeline cards from the web appear in the app.
- [ ] Add an idea in the app: it's on creatoros.onl after a refresh.
- [ ] Edit a script's hook in the app, then on the web: each side shows the
      other's change.
- [ ] Move a card to Filming in the app: the web's pipeline shows it there.
- [ ] A due date set in the app shows on the web, and the other way round.

## 3. Offline, then resync

- [ ] Turn on Airplane Mode. The app says it's offline, calmly, and
      nothing looks broken.
- [ ] Offline, add an idea, write in a script and move a card. Each shows
      as waiting to sync.
- [ ] Force-quit the app and open it again, still offline: everything you
      did is still there.
- [ ] Turn Airplane Mode off. Within a few seconds the waiting marks clear,
      and the web shows all three changes.
- [ ] Edit the same script on the web while the iPhone is offline, then
      reconnect: neither edit is lost silently.

## 4. The team (Apple Intelligence)

- [ ] In a script, Next Beat: "Writer is drafting…" appears and the text
      streams in. The draft is labeled with the Writer, a kind and a
      confidence. Accept puts it in your text; Dismiss leaves your text
      alone, and Undo brings the draft back.
- [ ] In a room, the Researcher's brief and the Packager's titles each
      carry a label. Nothing a teammate writes changes your text until you
      accept it.
- [ ] Turn Apple Intelligence off in Settings: drafting shows that the team
      isn't available and why, with no made-up text. Rules-based tools
      (Tighten by rules, the beat outline) still work.

## 5. Filming with AirPods

- [ ] In a room with a script, Film a Take. Camera and microphone
      permission are asked for here, the first time, with the app's own
      words.
- [ ] Connect AirPods. The microphone picker lists them, and the note
      says Bluetooth mics record at call quality.
- [ ] Record a 20-second take with the script scrolling over the camera.
      The countdown, the recording time and the level meter all work.
- [ ] Play the take back: the sound is from the AirPods, in sync with the
      picture.
- [ ] Take the AirPods out mid-take: recording carries on with the
      iPhone's microphone, or stops and says why. It never loses the take.
- [ ] Teleprompter Only: the script scrolls, speed changes with a drag,
      mirroring works, and the screen doesn't lock while it's open.

## 6. Take Check

- [ ] Open the take you just filmed and run Take Check. It never asks for
      speech recognition permission (it's on device). If it does, see
      docs/APP_STORE.md, "Before the first submission".
- [ ] The report lists lines you skipped or changed, with times, and is
      labeled. Tapping a line jumps the video to it.
- [ ] Put the iPhone in Airplane Mode and run it again: it still works.

## 7. Widgets

- [ ] Add the "Next video" and "Ready to film" widgets to the Home Screen.
      They show the same video and count as the app.
- [ ] Move that video to another stage in the app, then go home: the
      widget catches up within a minute.
- [ ] Tap "Next video": the app opens to that video. Tap "Ready to film":
      the app opens on Home.
- [ ] Sign out, then go home: the widgets show this iPhone's sample videos,
      not the account's.

## 8. Share Extension

- [ ] In YouTube, Share › CreatorOS on a video. "Save to CreatorOS" shows
      the video's title, which you can edit. Save.
- [ ] Do the same from Safari on a web page, and with selected text.
- [ ] Open CreatorOS: each one is in Idea Lab with its link, and syncs.
- [ ] If the sheet says "Not available on this iPhone yet", the App Group
      isn't set up for this signing team (docs/APP_STORE.md, step 3).

## 9. App Lock (Face ID)

- [ ] Settings › App Lock: turn it on. Face ID asks for permission once,
      with the app's own words.
- [ ] Leave the app and come back: it's locked, and the app switcher
      shows the shield, not your scripts.
- [ ] Face ID unlocks it. Failing Face ID offers the passcode.
- [ ] Turn App Lock off: the app opens straight in again.

## 10. Reminders

- [ ] Set a due date on a card: the app offers a reminder and only then
      asks for notification permission.
- [ ] The reminder arrives at the time set in Settings › Notifications.
      Tapping it opens that video's room.

## 11. Account deletion

Use the second account, never your own.

- [ ] Settings (the person icon, top right) › the account row › Delete
      Account. The confirmation says plainly what's deleted.
- [ ] Confirm. The app signs out, Settings offers Sign In, and none of the
      account's ideas or scripts are left on the iPhone.
- [ ] Signing in to creatoros.onl with that account fails: it's gone.
- [ ] Signed out, Settings › Delete Data on This iPhone removes what was
      made on the iPhone and puts the sample videos back.

## 12. Last look

- [ ] Turn on VoiceOver and go once through Home, Ideas, a room and a
      script. Every button says what it does.
- [ ] Set text size to the largest accessibility size: nothing is cut off
      on Home, Ideas, a room or Settings.
- [ ] Turn on Reduce Motion: nothing slides or shimmers; things fade.
- [ ] Settings › About shows this build's version and number.
- [ ] Settings › About › Diagnostics has no new hang or crash reports from
      this pass. If it does, share one and note it here.

Signed off by: ________ Build: ________ Date: ________
