# App Store submission (prompt 40)

What App Review and App Store Connect will ask, with the answers for
CreatorOS as it's built today. Anything marked **You** is Ayaan's to fill in
or do. Submitting needs the paid Apple Developer Program ($99/yr); nothing
here has been sent to Apple.

## Before the first submission

1. **Join the Apple Developer Program** (paid). App Store Connect,
   TestFlight and Sign in with Apple all need it.
2. **Turn on Sign in with Apple** (guideline 4.8: the app offers Google
   sign-in, so it must offer Sign in with Apple too):
   - Add the Sign in with Apple capability to the CreatorOS target. This
     puts `com.apple.developer.applesignin` in `CreatorOS.entitlements`.
   - Configure Better Auth's Apple provider in the web repo so
     `POST /api/auth/sign-in/social` with
     `{"provider":"apple","idToken":{"token","nonce"}}` returns a session
     in the `set-auth-token` header, like email sign-in.
   - Set `FeatureFlags.signInWithAppleBuildEnabled = true` in
     `AppConfig.swift`. The button then appears on the sign-in sheet,
     above Google and Discord.
   - Test it on a real iPhone: the first sign-in, then signing in again
     (Apple shares the name and email only the first time).
3. **Register the App Group** `group.ayaan.kumar.CreatorOS` on the paid
   team. The app, the widget and the share extension all list it in
   their entitlements (checked December 25, 2026), and all three must be
   signed by the same team.
4. **Check on a real iPhone** that Take Check doesn't ask for speech
   recognition permission. It uses the on-device `SpeechTranscriber`, and
   the app has no `NSSpeechRecognitionUsageDescription`. If iOS asks, add
   one, for example: "CreatorOS listens to your takes on this iPhone to
   check them against your script. The audio never leaves your iPhone."

## Privacy manifests

Each bundle has its own `PrivacyInfo.xcprivacy`:

| Bundle          | Tracking | Data collected                           | Required-reason APIs  |
| --------------- | -------- | ---------------------------------------- | --------------------- |
| CreatorOS       | No       | Name, email, user ID, other user content | UserDefaults (CA92.1) |
| Widget          | No       | None                                     | None                  |
| Share extension | No       | None (the app uploads what it saves)     | None                  |

What was checked:

- **UserDefaults:** used only by the app, for its own settings and local
  logs (reason CA92.1). The widget and share extension share files in the
  App Group container, not defaults.
- **File timestamps, boot time, disk space, keyboards:** none of these
  APIs are called in any target.
- Apple's frameworks (SwiftData, WidgetKit, FoundationModels) carry
  their own manifests.

Check again whenever new code reads defaults, file dates, disk space or
uptime, or a new extension is added.

## Privacy nutrition labels (App Store Connect)

**Tracking:** none. No third-party SDKs, no ads, no analytics, no data
broker. "Data Used to Track You": nothing.

**Data Linked to You.** It's collected only when signed in, to sync with
creatoros.onl. Every type's only purpose is **App Functionality**:

| Category     | Type               | Why                                                         |
| ------------ | ------------------ | ----------------------------------------------------------- |
| Contact Info | Name               | The account's name, shown in Settings and Home's greeting   |
| Contact Info | Email Address      | Signing in and the account                                  |
| Identifiers  | User ID            | The account ID that the creator's work belongs to           |
| User Content | Other User Content | Ideas, scripts, pipeline cards, video rooms, Channel Memory |

**Not collected** (it stays on the iPhone or isn't used):

- Photos or videos: takes are filmed and kept on the iPhone.
- Audio: recorded with takes and transcribed on device by Take Check.
- Diagnostics: MetricKit reports stay on the iPhone. A person can share
  one as JSON from Settings › About › Diagnostics, by their own choice.
- Location, contacts, health, financial data, browsing history.
- Usage data or product interaction: nothing is measured.

**YouTube data:** the server reads the creator's own channel numbers
through the YouTube API after they connect YouTube on the web. That's
covered by the web app's privacy policy. **You:** make sure the privacy
policy URL in App Store Connect covers both.

## Age rating answers

All "None", which gives **4+**:

- Violence, sexual content, profanity, horror, drugs, gambling, contests:
  none.
- Unrestricted web access: **No**. The app opens only creatoros.onl
  account pages and the system sign-in sheet.
- User-generated content shared with other people: **No**. Everything is
  private to the account.
- Messaging or chat: **No**.
- AI-generated content: the on-device model words suggestions inside the
  creator's own workspace. If the questionnaire asks about generative AI,
  answer yes and describe it that way.

## App Review notes (paste into App Store Connect)

> CreatorOS is a workspace for YouTube creators: ideas, scripts, a
> production pipeline, filming with a teleprompter, and channel numbers.
>
> - You can use the whole app without an account: tap Skip on the first
>   screen, or choose "Continue Without an Account" on the second. Your work stays on the
>   iPhone, with sample data so every screen has something in it.
> - To see sync, sign in with the demo account below.
> - AI suggestions run on device with Apple Intelligence where it's
>   available. They're always labeled and never change the creator's text
>   unless the creator accepts them. Without Apple Intelligence, the app
>   says so and works without AI.
> - Channel numbers come from YouTube after the creator connects YouTube
>   on creatoros.onl. The demo account has no channel, so those screens
>   show how to connect one.
> - Account deletion: Settings (the person icon, top right) › your account
>   › Delete Account.

## Demo account (You)

| Field    | Value                                                                                                                                |
| -------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| Email    |                                                                                                                                      |
| Password |                                                                                                                                      |
| Notes    | A verified email account with a few ideas and scripts in it. No YouTube channel, unless you'd like reviewers to see channel numbers. |

Make it on creatoros.onl, verify the email, and sign in once on an iPhone
to check it. Never put the password in this repo; type it straight into App
Store Connect.

## Account deletion (guideline 5.1.1(v))

- **Signed in:** Settings (the person icon, top right of every tab) › the
  account row › **Delete Account**, then confirm. It calls
  `DELETE /api/v1/account`, which revokes Google and deletes the user,
  then signs out and clears this iPhone's copy.
- **Signed out:** Settings › **Delete Data on This iPhone** removes
  everything stored on the device.

## Info.plist usage strings (checked)

| Key                            | Text                                                                                                                             |
| ------------------------------ | -------------------------------------------------------------------------------------------------------------------------------- |
| NSCameraUsageDescription       | CreatorOS uses the camera to film takes for your videos while your script scrolls on screen. Takes stay on this iPhone.          |
| NSMicrophoneUsageDescription   | CreatorOS uses the microphone to record sound for the takes you film, and shows its level so you can check it before you record. |
| NSPhotoLibraryUsageDescription | CreatorOS lets you choose a video from your library to add to a video room as a take. It only reads the videos you pick.         |
| NSFaceIDUsageDescription       | CreatorOS uses Face ID to unlock the app when App Lock is on, so your ideas and scripts stay private.                            |

Each says what the permission is for and where the data goes, in plain
words. Each is asked for only when its feature is first used. The widget
and share extension ask for nothing.

## Screenshot shot list

Use the 6.9" size (iPhone 18 Pro Max) and the 6.1" size (iPhone 17e).
Dark appearance, sample data, a full battery and 9:41 in the status bar
(`xcrun simctl status_bar booted override --time 9:41 --batteryLevel 100`).
One line of caption on each, in the app's voice.

1. **Home:** the next video with its one amber step, and Today.
   "Always know what to make next."
2. **Script page:** a script part-written in New York, with the Writer
   bar. "Write in one calm page."
3. **Writer draft in place:** a labeled proposal under a section.
   "Your team suggests. You decide."
4. **Pipeline:** the stage bar with counts and a few cards.
   "Every video, every stage."
5. **Filming:** the camera with the teleprompter over it (needs a real
   iPhone; the Simulator has no camera). "Film with your script in view."
6. **Growth:** the sentence, the chart and Try Next. This needs a channel
   with real captures, so take it on the demo account once it's
   connected. Never take it from sample data that looks real.
   "Advice from your own numbers."
7. **Widget:** the medium Next Video widget on the Home Screen.
   "Your next video, on your Home Screen."
8. **Ideas:** the capture bar and a series. "Catch ideas in a second."
