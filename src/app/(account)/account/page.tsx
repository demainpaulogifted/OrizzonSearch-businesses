import type { Metadata } from "next";
import Link from "next/link";
import { BadgeCheck, Building2, Heart, MessageSquareText, UserPlus } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { signOut } from "@/lib/auth/actions";
import { Badge, Button, ButtonLink, Card } from "@/components/ui";
import { AccountForm } from "./account-form";

export const metadata: Metadata = { title: "My account" };

export default async function AccountPage() {
  const user = await requireUser("/account");
  const supabase = await createClient();
  const { data: profile } = await supabase.from("profiles").select("*").eq("id", user.id).single();
  const { data: roles } = await supabase.from("user_roles").select("role").eq("user_id", user.id);

  return (
    <div className="mx-auto max-w-3xl space-y-4 px-4 py-8 lg:px-6">
      <Card className="p-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h1 className="text-xl font-extrabold text-navy-900">My account</h1>
            <p className="mt-1 flex items-center gap-2 text-sm text-navy-600">
              {user.email}
              {user.email_confirmed_at && (
                <Badge tone="success"><BadgeCheck className="size-3" /> Verified email</Badge>
              )}
            </p>
          </div>
          <form action={signOut}><Button variant="outline" type="submit">Sign out</Button></form>
        </div>
        <div className="mt-3 flex flex-wrap gap-1.5">
          {(roles ?? []).map((r) => (
            <Badge key={r.role} tone="brand">{r.role.replaceAll("_", " ")}</Badge>
          ))}
        </div>
      </Card>

      <Card className="p-6">
        <h2 className="mb-4 text-sm font-bold text-navy-900">Profile</h2>
        <AccountForm fullName={profile?.full_name ?? ""} phone={profile?.phone ?? ""} />
      </Card>

      <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
        {[
          { href: "/saved", label: "Saved", icon: Heart },
          { href: "/following", label: "Following", icon: UserPlus },
          { href: "/reviews", label: "My reviews", icon: MessageSquareText },
          { href: "/dashboard", label: "My businesses", icon: Building2 },
        ].map(({ href, label, icon: Icon }) => (
          <Link key={href} href={href} className="rounded-xl border border-line bg-white p-4 text-center hover:border-brand-600">
            <Icon className="mx-auto size-5 text-brand-600" />
            <span className="mt-1 block text-sm font-semibold text-navy-900">{label}</span>
          </Link>
        ))}
      </div>

      <Card className="bg-soft p-4 text-sm text-navy-600">
        Business-owner tools unlock when you submit your first business (Phase 2). Administrators
        see an extra Admin entry in the desktop navigation.
        <div className="mt-3"><ButtonLink href="/dashboard/businesses" size="sm">Add a business</ButtonLink></div>
      </Card>
    </div>
  );
}