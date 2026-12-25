import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Saved Businesses" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Saved Businesses"
      phase={2}
      description="Your shortlist of favourite businesses, saved to your account and available on any device."
    />
  );
}
