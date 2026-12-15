import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Platform Analytics" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Platform Analytics"
      phase={5}
      description="Growth, engagement, conversions and geographic performance."
    />
  );
}
