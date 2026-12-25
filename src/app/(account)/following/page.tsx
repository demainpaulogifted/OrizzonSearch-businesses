import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Following" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Following"
      phase={2}
      description="Businesses you follow, with their latest news, offers and events."
    />
  );
}
