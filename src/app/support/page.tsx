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
  title: "Support",
  description: "Get help with CreatorOS on the web and iPhone.",
};

// Also the Support URL on the App Store page, which Apple requires to lead
// to real contact information.
export default function SupportPage() {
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
        Support
      </h1>
      <p style={{ ...pStyle, marginTop: 8 }}>
        Need help, found a bug, or have an idea? Email{" "}
        <a
          href="mailto:support.creatoros@gmail.com"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
        >
          support.creatoros@gmail.com
        </a>
        . If something broke, tell us what you were doing, and whether you were
        on the website or the iPhone app.
      </p>
      <h2 style={h2Style}>I can&rsquo;t sign in</h2>
      <p style={pStyle}>
        Use{" "}
        <Link
          href="/forgot-password"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
        >
          Forgot password
        </Link>{" "}
        with the email on your account. This also works if you first signed up
        with Google or Discord and want a password instead.
      </p>
      <h2 style={h2Style}>Connecting or disconnecting YouTube</h2>
      <p style={pStyle}>
        Open{" "}
        <Link
          href="/settings"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
        >
          Settings
        </Link>{" "}
        on this website and use the YouTube section. CreatorOS only reads your
        channel&rsquo;s numbers. It can&rsquo;t post, edit, or delete anything.
        Disconnecting deletes the YouTube data we saved.
      </p>
      <h2 style={h2Style}>Deleting your account</h2>
      <p style={pStyle}>
        On the website, open{" "}
        <Link
          href="/settings"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
        >
          Settings
        </Link>{" "}
        and choose Delete my account. In the iPhone app, tap the person icon,
        then your account, then Delete Account. This can&rsquo;t be undone.
      </p>
      <h2 style={h2Style}>Getting a copy of your data</h2>
      <p style={pStyle}>
        Email us from the address on your account and tell us what you need.
      </p>
      <h2 style={h2Style}>Stopping emails</h2>
      <p style={pStyle}>
        Every marketing email has an unsubscribe link at the bottom.
      </p>
      <h2 style={h2Style}>AI suggestions don&rsquo;t show in the iPhone app</h2>
      <p style={pStyle}>
        They need iOS 26 or later and an iPhone with Apple Intelligence turned
        on. The rest of the app works without it.
      </p>

      <p style={{ ...pStyle, marginTop: 36 }}>
        See also our{" "}
        <Link
          href="/privacy"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
        >
          Privacy Policy
        </Link>{" "}
        and{" "}
        <Link
          href="/terms"
          className="glow-text"
          style={{ color: "var(--color-accent)" }}
        >
          Terms of Service
        </Link>
        .
      </p>
    </div>
  );
}
