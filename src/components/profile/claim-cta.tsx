import Link from "next/link";

export function ClaimCta({ slug, claimStatus }: { slug: string; claimStatus: string | null }) {
  if (claimStatus === "claimed" || claimStatus === "verified") return null;
  return (
    <p className="text-xs text-navy-500">
      Own this business?{" "}
      <Link href={`/claim/${slug}`} className="font-medium text-primary-700 underline underline-offset-2 hover:text-primary-600">
        Claim this listing
      </Link>
    </p>
  );
}