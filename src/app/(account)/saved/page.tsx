import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Saved Businesses" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Saved Businesses"
      phase={2}
      description="Your saved businesses, synced to your account."
    />
  );
}
