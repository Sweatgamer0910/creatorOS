import Image from "next/image";
import Link from "next/link";

export default function LandingFooter() {
  return (
    <footer
      style={{
        position: "relative",
        zIndex: 1,
        padding: "40px 32px",
        borderTop: "1px solid rgba(245,243,238,0.08)",
        display: "flex",
        alignItems: "center",
        justifyContent: "space-between",
        flexWrap: "wrap",
        gap: 16,
        fontSize: 13,
        color: "#5B6270",
      }}
    >
      <div
        style={{
          display: "flex",
          alignItems: "center",
          gap: 10,
          fontFamily: "var(--font-display)",
          fontWeight: 600,
          fontSize: 18,
          letterSpacing: "-0.01em",
          color: "#F5F3EE",
        }}
      >
        <Image
          src="/logo.png"
          alt=""
          width={26}
          height={26}
          style={{
            borderRadius: 7,
            boxShadow: "0 0 18px rgba(245,166,35,0.4)",
            flexShrink: 0,
          }}
        />
        CreatorOS
      </div>
      <div style={{ display: "flex", gap: 32, fontSize: 13, flexWrap: "wrap" }}>
        <a href="#workspace-assembly-track" className="glow-text">
          Product
        </a>
        <a href="#features" className="glow-text">
          Features
        </a>
        <a href="#confidence" className="glow-text">
          How AI works here
        </a>
        <Link href="/blog" className="glow-text">
          Blog
        </Link>
        <Link href="/privacy" className="glow-text">
          Privacy
        </Link>
        <Link href="/terms" className="glow-text">
          Terms
        </Link>
        <Link href="/support" className="glow-text">
          Support
        </Link>
      </div>
      <div>© {new Date().getFullYear()} CreatorOS</div>
    </footer>
  );
}
