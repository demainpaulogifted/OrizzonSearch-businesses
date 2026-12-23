import Link from "next/link";
import { BadgeCheck } from "lucide-react";
import { buttonClasses } from "@/components/ui";

export function ClaimCta({ slug, claimStatus }: { slug: string; claimStatus: string | null }) {
  if (claimStatus === "claimed" || claimStatus === "verified") return null;
  return (
    <section className="flex flex-col gap-3 rounded-xl border border-primary-600/20 bg-primary-50 p-4 sm:flex-row sm:items-center sm:justify-between">
      <div>
        <p className="text-sm font-extrabold text-navy-900">Own this business?</p>
        <p className="mt-0.5 text-xs text-navy-600">Claim this listing free to update details, reply to reviews and get the verified badge.</p>
      </div>
      <Link href={`/dashboard?claim=${slug}`} className={buttonClasses("primary", "sm", "shrink-0")}>
        <BadgeCheck className="size-4" /> Claim this listing
      </Link>
    </section>
  );
}