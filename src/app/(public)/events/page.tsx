import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Events" };

export default function EventsPage() {
  return (
    <PhasePlaceholder
      title="Events"
      phase={3}
      description="Public event discovery: search, location/date/category filters, featured and sponsored events are implemented in Phase 3 on this route."
    />
  );
}