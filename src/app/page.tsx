import { auth } from "@/lib/auth";
import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { isHealthScorePublic } from "@/lib/health-score/visibility";
import LandingScrollTracker from "@/components/landing/LandingScrollTracker";
import LandingSceneLoader from "@/components/landing/LandingSceneLoader";
import LandingNav from "@/components/landing/LandingNav";
import Hero from "@/components/landing/Hero";
import PipelineSection from "@/components/landing/PipelineSection";
import WorkspaceAssembly from "@/components/landing/WorkspaceAssembly";
import Manifesto from "@/components/landing/Manifesto";
import FeatureGrid from "@/components/landing/FeatureGrid";
import ConfidenceSystem from "@/components/landing/ConfidenceSystem";
import HealthCheckPromo from "@/components/landing/HealthCheckPromo";
import BlogTeaser from "@/components/landing/BlogTeaser";
import ClosingCTA from "@/components/landing/ClosingCTA";
import LandingFooter from "@/components/landing/LandingFooter";

export default async function LandingPage({
  searchParams,
}: {
  searchParams: Promise<{ preview?: string }>;
}) {
  // A returning, already-signed-in visitor hitting "/" (bookmark, typed
  // URL, etc.) wants their dashboard, not the marketing pitch again —
  // except with ?preview=1, an escape hatch for testing the landing page
  // itself without having to log out first.
  const [session, { preview }] = await Promise.all([
    auth.api.getSession({ headers: await headers() }),
    searchParams,
  ]);
  if (session && !preview) redirect("/dashboard");
  const showHealthCheck = isHealthScorePublic();

  return (
    <div
      style={{
        position: "relative",
        minHeight: "100vh",
        backgroundColor: "#030304",
        backgroundImage:
          "radial-gradient(ellipse at 50% 20%, rgba(245,166,35,0.10), transparent 60%)",
      }}
    >
      <LandingScrollTracker />
      <LandingSceneLoader />

      <div style={{ position: "relative", zIndex: 1 }}>
        <LandingNav showHealthCheck={showHealthCheck} />
        <Hero showHealthCheck={showHealthCheck} />
        <PipelineSection />
        <WorkspaceAssembly />
        <Manifesto />
        <FeatureGrid showHealthScore={showHealthCheck} />
        <ConfidenceSystem />
        {showHealthCheck && <HealthCheckPromo />}
        <BlogTeaser />
        <ClosingCTA />
        <LandingFooter />
      </div>
    </div>
  );
}
