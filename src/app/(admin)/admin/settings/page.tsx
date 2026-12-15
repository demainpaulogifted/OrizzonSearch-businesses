import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Platform Settings" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Platform Settings"
      phase={5}
      description="Global defaults, country overrides and encrypted gateway credentials."
    />
  );
}
