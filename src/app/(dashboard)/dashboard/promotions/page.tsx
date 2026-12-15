import type { Metadata } from "next";
import Link from "next/link";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Promotions" };

export default function PromotionsPage() {
  return (
    <PhasePlaceholder
      title="Event & Business Promotions"
      phase={3}
      description="Promote approved events with centrally priced campaigns. Campaigns, targeting, payments and analytics are fully implemented in Phase 4."
    />
  );
}