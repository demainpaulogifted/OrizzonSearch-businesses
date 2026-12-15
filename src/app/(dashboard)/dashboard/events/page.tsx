import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Event Planner" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Event Planner"
      phase={3}
      description="Create events hosted by your approved, eligible business locations."
    />
  );
}
