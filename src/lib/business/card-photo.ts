// Card photo policy: profile-picture-first for NEW businesses only.
// Businesses created on/after this cutoff show their profile picture (logo_url)
// on discovery cards. Older businesses keep the original cover-first look.
// Pure helper - safe to import from server and client components.
export const PROFILE_FIRST_CUTOFF_ISO = "2026-12-20T10:16:30.456Z";
const CUTOFF_MS = Date.parse(PROFILE_FIRST_CUTOFF_ISO);

export function cardPhoto(
  logoUrl?: string | null,
  coverImageUrl?: string | null,
  createdAt?: string | null
): string | null {
  const ts = createdAt ? Date.parse(createdAt) : NaN;
  const profileFirst = Number.isFinite(ts) && ts >= CUTOFF_MS;
  if (profileFirst) return logoUrl || coverImageUrl || null;
  return coverImageUrl || logoUrl || null;
}
