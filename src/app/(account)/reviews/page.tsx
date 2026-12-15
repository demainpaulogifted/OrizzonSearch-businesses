import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "My Reviews" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="My Reviews"
      phase={2}
      description="Reviews you have written, with edit and moderation status."
    />
  );
}
