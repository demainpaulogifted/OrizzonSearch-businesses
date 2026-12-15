import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Payments" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Payments"
      phase={4}
      description="Listing fees, subscriptions and promotion payments via the shared payment system."
    />
  );
}
