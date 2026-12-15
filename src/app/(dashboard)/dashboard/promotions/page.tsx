import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Promotions" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="Promotions"
      phase={3}
      description="Promote approved events with centrally priced campaigns."
    />
  );
}
