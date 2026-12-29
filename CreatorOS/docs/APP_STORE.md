# App Store submission (prompt 40)

What App Review and App Store Connect will ask, with the answers for
CreatorOS as it's built today. Anything marked **You** is Ayaan's to fill in
or do. Submitting needs the paid Apple Developer Program ($99/yr); nothing
here has been sent to Apple.

## Store page text

Written December 26, 2026, from what the app does today. Paste each block
into App Store Connect. Lengths are inside Apple's limits.

### Name (30 of 30)

> CreatorOS All-in-One Workspace

Ayaan chose "CreatorOS: All-in-One Workspace" on December 26, 2026. With the
colon it's 31 characters, one over Apple's limit, so the colon is dropped.
The name under the icon stays "CreatorOS".

There's already an app called **Creator OS** on the App Store (a social
media scheduler, by another developer), and a **CreatorOS** on Google Play.
Apple can still reject a name that confuses people, and App Store Connect
says whether a name is free when you create the app. Whether the other
developers have rights to the name is a legal question, worth asking someone
qualified before you spend money on the brand.

### Subtitle (28 of 30)

> Plan, script and film videos

### Promotional text (up to 170; can change any time)

> Your next video, always one clear step away. Catch the idea, write the script, film with your words on screen, and see what's left to do.

### Description (up to 4,000)

> CreatorOS is a calm place to make videos, from the first idea to the day you publish.
>
> Most creators keep ideas in Notes, scripts in a doc and deadlines in their head. CreatorOS keeps each video in one room, so you always know what to do next.
>
> CATCH IDEAS FAST
> • Save an idea in a second, or share a link straight from Safari or YouTube.
> • Group ideas into a series and keep the episodes in order.
>
> WRITE THE SCRIPT
> • One quiet page for your hook, intro, body and outro.
> • See the word count and about how long it takes to read.
> • Go back to an earlier version whenever you want.
>
> FILM WITH YOUR SCRIPT IN VIEW
> • A teleprompter that scrolls over the camera while you record.
> • Take Check compares your take with your script and shows any lines you skipped. It runs on your iPhone.
>
> FINISH WHAT YOU START
> • Follow every video from Idea to Published.
> • Set due dates and get a reminder before they pass.
> • Keep your next video on your Home Screen and Lock Screen.
>
> HELP THAT ASKS FIRST
> • AI teammates can suggest hooks, titles, a shot list or a first draft.
> • Every suggestion is labeled, and nothing changes your words until you accept it.
> • The AI runs on your iPhone. Your scripts aren't sent to an AI company.
>
> LEARN FROM YOUR OWN CHANNEL
> • Connect your YouTube channel on our website to see your recent views, subscribers and videos.
> • Get advice based on your own numbers, with the reason behind it.
>
> PRIVATE BY DESIGN
> • Use it without an account. Your work stays on your iPhone.
> • Sign in if you want it to sync with creatoros.onl.
> • The videos you film never leave your iPhone unless you share them.
> • No ads.
>
> CreatorOS is free.
>
> AI suggestions need an iPhone with Apple Intelligence, turned on, and iOS 26 or later. Take Check needs iOS 26 or later and a supported iPhone. Everything else works on iOS 17 or later.
>
> CreatorOS is an independent app. It isn't made or endorsed by YouTube or Google.
>
> Privacy: https://www.creatoros.onl/privacy
> Terms: https://www.creatoros.onl/terms

### Keywords (up to 100 bytes)

> teleprompter,ideas,content,calendar,channel,vlog,shotlist,storyboard,hook,planner,recording

No spaces after the commas. Words already in the name and subtitle aren't
repeated, and "YouTube" is left out because Apple doesn't allow other
companies' names here.

### Everything else on the page

| Field              | Answer                                                          |
| ------------------ | --------------------------------------------------------------- |
| Primary category   | Productivity                                                    |
| Secondary category | Photo & Video                                                   |
| Price              | Free, no in-app purchases                                       |
| Privacy policy URL | https://www.creatoros.onl/privacy                               |
| Support URL        | https://www.creatoros.onl/support (live once its web PR merges) |
| Marketing URL      | https://www.creatoros.onl                                       |
| Copyright          | 2026 and the legal name on the developer account (**You**)      |
| License            | Apple's standard agreement                                      |
| What's New         | Not shown for the first version                                 |

The health score and other numbers CreatorOS works out itself aren't
mentioned on purpose. YouTube allows them only after its derived-metrics
amendment is accepted.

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

5. **Run prompts 64 to 66** in `PROMPTS.md`. Until 64 is done, widgets and
   "Save to CreatorOS" don't work on a real iPhone. Until 65 is done, the
   privacy answers below aren't true.
6. **Settle YouTube's derived-metrics amendment** (https://support.google.com/youtube/contact/yt_api_form,
   Section 5), or hide the health score before submitting.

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

These answers assume prompt 65 is done.

**Tracking:** none. No third-party SDKs, no ads, no analytics, no data
broker. "Data Used to Track You": nothing.

**Data Linked to You.** It's collected only when signed in, to sync with
creatoros.onl. Every type's purpose is **App Functionality**. Name and Email
Address also need **Developer's Advertising or Marketing**, because people
who sign up get product emails, and Apple counts those as marketing:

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
covered by https://www.creatoros.onl/privacy, which covers the website and
the app (updated December 26, 2026).

## Age rating answers

The answers below are all "None" or "No", which Apple works out as **4+**.
Then choose **Override to Higher Age Rating** and pick **13+**. Our terms say
people must be 13 or older, and Apple requires the rating to match that.

- Violence, sexual content, profanity, horror, drugs, gambling, contests:
  none.
- Unrestricted web access: **No**. Links open in Safari, and sign-in uses
  the system sheet.
- Advertising: **No**. Parental controls and age assurance: **No**.
- Social media: **No**.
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

Take them on the largest Pro Max simulator (1320 × 2868 pixels) and on a Pro
simulator (1206 × 2622). Check the pixel size of the first one before taking
the rest. Don't use an iPhone 17e: its size isn't on Apple's list for the
medium display. PNG or JPEG, no transparency, up to 10 per size.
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
