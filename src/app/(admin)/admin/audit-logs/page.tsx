import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Audit Logs" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Audit Logs"
      phase={5}
      description="Immutable records of sensitive administrative actions. Never contains secrets."
    />
  );
}
