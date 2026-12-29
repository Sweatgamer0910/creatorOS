import Link from "next/link";

const h2Style: React.CSSProperties = {
  fontFamily: "var(--font-display)",
  fontSize: 20,
  fontWeight: 600,
  color: "var(--color-text)",
  marginTop: 36,
};

const pStyle: React.CSSProperties = {
  color: "var(--color-text-muted)",
  fontSize: 15,
  lineHeight: 1.7,
  marginTop: 10,
};

export const metadata = {
  title: "Privacy Policy",
};

export default function PrivacyPage() {
  return (
    <div style={{ padding: "64px 24px 96px", maxWidth: 720, margin: "0 auto" }}>
      <Link
        href="/"
        className="glow-text"
        style={{
          fontSize: 13,
          color: "var(--color-text-muted)",
          textDecoration: "none",
        }}
      >
        ← CreatorOS
      </Link>
      <h1
        style={{
          fontFamily: "var(--font-display)",
          fontSize: "clamp(28px, 4vw, 36px)",
          color: "var(--color-text)",
          marginTop: 16,
        }}
      >
        Privacy Policy
      </h1>
      <p style={{ ...pStyle, marginTop: 8 }}>Last updated December 26, 2026.</p>

      <p style={pStyle}>
        CreatorOS (&ldquo;we&rdquo;, &ldquo;us&rdquo;) is a tool for planning,
        writing, and tracking YouTube content. This page covers the CreatorOS
        website and the CreatorOS iPhone app. It explains what we collect, why,
        and how to remove it.
      </p>

      <h2 style={h2Style}>What we collect</h2>
      <p style={pStyle}>
        <strong>Account information</strong>: your name, email address, and
        profile picture if you have one. You give us these when you create an
        account, or they come from your Google or Discord profile if you sign up
        that way. If you use a password, we store only a scrambled (hashed)
        version of it. For security, we also keep the IP address and browser or
        device type of each signed-in session.
      </p>
      <p style={pStyle}>
        <strong>YouTube data</strong>: if you connect a YouTube channel, we
        request read-only access through the YouTube Data and YouTube Analytics
        APIs. We read your channel&rsquo;s name, picture, and public totals
        (subscribers, views, and number of videos), daily views, watch time, and
        subscribers gained, and the title, publish date, views, likes, and
        comment count of your videos. We use this only to show you your own
        numbers and to give you recommendations based on them, in features such
        as the Dashboard, Analytics, Growth Coach, Health Score, and the
        Analyst. We never ask for permission to upload, edit, or delete anything
        on your channel.
      </p>
      <p style={pStyle}>
        <strong>Content you create</strong>: the ideas, scripts and their
        earlier versions, series, and pipeline entries and due dates you save in
        CreatorOS, so they&rsquo;re there when you come back and on your other
        devices.
      </p>
      <p style={pStyle}>
        <strong>Video rooms and Channel Memory</strong>: if you use the iPhone
        app while signed in, we also store your video rooms (the brief, title
        options, thumbnail notes, shot list, research notes and links, and
        filming checklist), the suggestions the AI teammates made in them and
        whether you accepted, edited, or dismissed each one, and your Channel
        Memory (the notes about your voice, audience, format, and lessons that
        you choose to keep).
      </p>
      <p style={pStyle}>
        <strong>Email signups</strong>: if you join our waitlist, we store your
        email address. If you ask for tips after a free Channel Health check, we
        store your email address, the name of the channel you checked, and its
        score.
      </p>

      <h2 style={h2Style}>The iPhone app</h2>
      <p style={pStyle}>
        <strong>What stays on your iPhone</strong>: the videos you film or
        import, their sound and transcripts, and the thumbnail pictures you
        check are kept on your iPhone. We never receive them. If you use the app
        without signing in, your ideas, scripts, rooms, and memory stay on your
        iPhone too.
      </p>
      <p style={pStyle}>
        <strong>What syncs</strong>: when you&rsquo;re signed in, the content
        and video rooms described above are sent to our servers so they match
        the website. If you choose to send a Take Check result to a video room,
        we store its summary, which can include times and lines from your
        script, but not the video, the sound, or the full transcript.
      </p>
      <p style={pStyle}>
        <strong>AI features</strong>: the app&rsquo;s AI runs on your iPhone,
        using Apple&rsquo;s built-in model. We don&rsquo;t send your content to
        an outside AI company, and we don&rsquo;t use it to train AI.
      </p>
      <p style={pStyle}>
        <strong>Permissions</strong>: the app asks before using your camera and
        microphone (to film takes), your photo library (only for videos and
        pictures you pick), Face ID (to unlock the app, handled by your iPhone,
        so we never see your face data), and notifications (for reminders you
        turn on). You can change these at any time in your iPhone&rsquo;s
        Settings.
      </p>
      <p style={pStyle}>
        <strong>Tracking</strong>: the app has no ads and doesn&rsquo;t track
        you across other companies&rsquo; apps or websites. Some account pages
        open the CreatorOS website, where the website analytics described below
        apply.
      </p>

      <h2 style={h2Style}>YouTube API Services</h2>
      <p style={pStyle}>
        CreatorOS uses YouTube API Services. By connecting a YouTube channel,
        you also agree to the{" "}
        <a
          href="https://www.youtube.com/t/terms"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
          target="_blank"
          rel="noopener noreferrer"
        >
          YouTube Terms of Service
        </a>
        . CreatorOS&rsquo;s use and transfer of information received from Google
        APIs adheres to the{" "}
        <a
          href="https://developers.google.com/terms/api-services-user-data-policy"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
          target="_blank"
          rel="noopener noreferrer"
        >
          Google API Services User Data Policy
        </a>
        , including the Limited Use requirements. You can review or revoke
        CreatorOS&rsquo;s access to your Google account at any time from{" "}
        <a
          href="https://myaccount.google.com/permissions"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
          target="_blank"
          rel="noopener noreferrer"
        >
          Google&rsquo;s security settings
        </a>{" "}
        or from{" "}
        <Link
          href="/settings"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
        >
          CreatorOS Settings
        </Link>
        . Google&rsquo;s own handling of your data is described in the{" "}
        <a
          href="https://policies.google.com/privacy"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
          target="_blank"
          rel="noopener noreferrer"
        >
          Google Privacy Policy
        </a>
        .
      </p>

      <h2 style={h2Style}>What we don&rsquo;t do</h2>
      <p style={pStyle}>
        We don&rsquo;t sell your data, share it with advertisers, or use it to
        train any model outside of generating your own in-app recommendations.
        YouTube data is never shown to anyone but you.
      </p>

      <h2 style={h2Style}>Cookies and analytics</h2>
      <p style={pStyle}>
        The CreatorOS website uses essential cookies to keep you signed in. If
        you arrive through someone&rsquo;s invite link, a cookie remembers the
        invite code for 30 days. We also use analytics cookies from PostHog,
        which we use to see aggregate feature usage and, for signed-in sessions,
        a recording of on-screen activity (clicks, scrolling, navigation) to
        help us find bugs and understand what&rsquo;s actually useful. Session
        recordings mask all on-screen text and images so the content you view or
        type is never visible in a recording. We also use Vercel Analytics for
        basic, cookieless pageview counts. We don&rsquo;t use advertising
        cookies, and we don&rsquo;t sell or share data for cross-context
        behavioral advertising.
      </p>

      <h2 style={h2Style}>How we protect your data</h2>
      <p style={pStyle}>
        Security procedures are in place to protect the confidentiality of your
        data. All traffic to and from CreatorOS is encrypted in transit over
        HTTPS/TLS. Your account information and YouTube data are stored in a
        managed database that encrypts data at rest, and can only be reached
        through authenticated requests scoped to your own workspace — no other
        user or account can query or view your data. YouTube access tokens are
        stored and used server-side only; they are never exposed to the browser,
        to other users, or to any party outside the infrastructure providers
        required to run the app (see <em>Third parties</em> below).
      </p>

      <h2 style={h2Style}>How long we keep it</h2>
      <p style={pStyle}>
        <strong>Your account and content</strong>: we keep these for as long as
        your account exists, or until you delete an item yourself.
      </p>
      <p style={pStyle}>
        <strong>YouTube data</strong>: we keep saved channel totals, video
        details, and video counts for up to 30 days, then delete them. While
        your channel is connected, we refresh them about once a day. If you
        disconnect YouTube in CreatorOS, we delete the YouTube data we stored
        right away. If you remove our access from your Google account instead,
        we delete it within 30 days.
      </p>
      <p style={pStyle}>
        <strong>Deleting your account</strong>: you can do this at any time from{" "}
        <Link
          href="/settings"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
        >
          Settings
        </Link>
        . It removes your account, content, video rooms, Channel Memory, and
        YouTube data from our live database right away, and we can&rsquo;t undo
        it.
      </p>
      <p style={pStyle}>
        <strong>Backups</strong>: we make encrypted backups so we can recover
        from a failure. Deleted data can remain in a backup for up to 30 days,
        until that backup expires.
      </p>
      <p style={pStyle}>
        <strong>Emails</strong>: if you delete your account, we also remove its
        email address from our email list, usually within minutes. If you only
        joined the waitlist or asked for Channel Health tips, we keep your
        address until you ask us to remove it. The name of a channel you checked
        is deleted within 30 days. Every marketing email has an unsubscribe
        link. To be removed completely, email{" "}
        <a
          href="mailto:support.creatoros@gmail.com"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
        >
          support.creatoros@gmail.com
        </a>
        .
      </p>
      <p style={pStyle}>
        <strong>On your iPhone</strong>: videos and other files kept by the app
        stay there until you delete them or delete the app. Your own iPhone
        backups may include them.
      </p>

      <h2 style={h2Style}>Children&rsquo;s privacy</h2>
      <p style={pStyle}>
        CreatorOS is not directed to children under 13, and we don&rsquo;t
        knowingly collect personal information from anyone under 13. If you
        believe a child under 13 has given us information, contact us below and
        we&rsquo;ll delete it.
      </p>

      <h2 style={h2Style}>Your rights</h2>
      <p style={pStyle}>
        You can see, correct, and delete your content in CreatorOS, and delete
        your account from{" "}
        <Link
          href="/settings"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
        >
          Settings
        </Link>
        . To get a copy of your data, or for help with any of this, email us and
        we&rsquo;ll respond within 30 days. If you&rsquo;re a California
        resident, you may have additional rights under the CCPA, including the
        right to know what personal information we hold about you and to request
        its deletion — as stated above, we don&rsquo;t sell or share personal
        information. To exercise any of these rights, contact us below; we
        won&rsquo;t discriminate against you for doing so.
      </p>

      <h2 style={h2Style}>Third parties</h2>
      <p style={pStyle}>
        We use Google and Discord for sign-in, and Google for YouTube data. We
        also use service providers to run CreatorOS: hosting and pageview
        analytics (Vercel), database (Neon), rate limiting and session storage
        (Upstash), background jobs such as scheduled emails and the daily
        YouTube refresh (Inngest), encrypted backup storage (GitHub), account
        and marketing email (Resend), product analytics and session recording
        (PostHog), and error monitoring (Sentry). We share your data with them
        only so they can operate CreatorOS on our behalf. We may also share
        information if the law requires it.
      </p>

      <h2 style={h2Style}>Changes to this policy</h2>
      <p style={pStyle}>
        We may update this policy as the app changes. If a change is material,
        we&rsquo;ll make reasonable efforts to let existing users know (e.g.
        email or an in-app notice) before it takes effect.
      </p>

      <h2 style={h2Style}>Contact</h2>
      <p style={pStyle}>
        Questions about this policy or your data — Ayaan Kumar,{" "}
        <a
          href="mailto:support.creatoros@gmail.com"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
        >
          support.creatoros@gmail.com
        </a>
        .
      </p>
    </div>
  );
}
