import Link from "next/link";

// Shown instead of the checker while the score is hidden
// (src/lib/health-score/visibility.ts). Old shared links still land here.
export default function ChannelHealthPaused() {
  return (
    <div className="mx-auto flex min-h-[70vh] max-w-[560px] flex-col items-center justify-center px-6 text-center">
      <h1 className="font-display text-[clamp(28px,4.5vw,40px)] font-semibold tracking-[-0.02em] text-[var(--color-text)]">
        The Channel Health Check is paused
      </h1>
      <p className="mt-4 text-[15px] leading-relaxed text-[var(--color-text-muted)]">
        You can still plan, write and track your videos in CreatorOS, and see
        your own channel&apos;s numbers. It&apos;s free.
      </p>
      <Link
        href="/signup"
        className="glow-interactive mt-8 inline-block rounded-[10px] bg-[var(--color-accent)] px-8 py-[14px] text-[15px] font-semibold text-[#030304] no-underline"
      >
        Sign up free
      </Link>
    </div>
  );
}
