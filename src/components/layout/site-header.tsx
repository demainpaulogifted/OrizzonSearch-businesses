import { getCurrentUser, getIsAdmin } from "@/lib/auth/guards";
import { Logo } from "@/components/ui";
import { DesktopNav, HeaderActions, MobileHeaderActions } from "@/components/layout/header-client";

export async function SiteHeader() {
  const user = await getCurrentUser();
  const isAdmin = await getIsAdmin(user);
  const headerUser = user?.email
    ? { email: user.email, name: (user.user_metadata?.full_name as string | undefined) ?? null }
    : null;

  return (
    <header className="sticky top-0 z-40 border-b border-line bg-white/95 backdrop-blur">
      <div className="mx-auto flex h-16 max-w-7xl items-center justify-between gap-3 px-4 lg:h-20 lg:px-6">
        <Logo withTagline />
        <DesktopNav isAdmin={isAdmin} />
        <HeaderActions user={headerUser} isAdmin={isAdmin} />
        <MobileHeaderActions user={headerUser} isAdmin={isAdmin} />
      </div>
    </header>
  );
}