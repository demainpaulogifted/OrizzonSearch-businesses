import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Workspace Overview" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Workspace Overview"
      phase={2}
      description="Owner overview: listings, locations, views and quick actions."
    />
  );
}
