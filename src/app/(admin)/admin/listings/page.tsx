import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Business Management" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Business Management"
      phase={5}
      description="Moderate, approve, reject, suspend and verify business listings and locations."
    />
  );
}
