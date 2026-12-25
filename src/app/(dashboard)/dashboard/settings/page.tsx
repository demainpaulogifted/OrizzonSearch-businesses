import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Workspace Settings" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Workspace Settings"
      phase={2}
      description="Defaults and contact preferences for your business workspace."
    />
  );
}
