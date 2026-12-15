import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Event Management" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Event Management"
      phase={5}
      description="Event approvals, moderation and featured placements."
    />
  );
}
