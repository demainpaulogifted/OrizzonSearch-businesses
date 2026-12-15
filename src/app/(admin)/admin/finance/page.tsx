import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Finance" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Finance"
      phase={5}
      description="Revenue, transactions, refunds and gateway performance from real records."
    />
  );
}
