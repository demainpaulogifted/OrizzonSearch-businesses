import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Price Settings" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Price Settings"
      phase={5}
      description="Versioned plans, upgrades, promotions, discounts, countries and currencies."
    />
  );
}
