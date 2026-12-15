import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Admin Overview" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Admin Overview"
      phase={5}
      description="Operational summaries for businesses, events, promotions and payments."
    />
  );
}
