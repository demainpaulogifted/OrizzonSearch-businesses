import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Advertising Manager" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Advertising Manager"
      phase={5}
      description="Campaigns, targeting, placements, budgets and analytics."
    />
  );
}
