$ErrorActionPreference = "Stop"
$utf8 = New-Object System.Text.UTF8Encoding($false)
$path = "src/app/(public)/[slug]/page.tsx"
$full = Join-Path (Get-Location) $path
$page = [IO.File]::ReadAllText($full)

# Ensure import exists
if ($page -notmatch "profile-maps-shell") {
  $page = $page.Replace(
    'import { ReviewForm } from "./review-form";',
    "import { ReviewForm } from `"./review-form`";`r`nimport { MapsStyleHeader, MapsStylePhotos, MapsStyleInfoHours } from `"./profile-maps-shell`";"
  )
  Write-Host "import added"
} else {
  Write-Host "import already present"
}

# --- HERO: replace cover + title block through ProfileActions ---
$oldHero = @'
          <div className="relative h-40 overflow-hidden rounded-xl bg-navy-900 md:h-60">
            {b.cover_image_url ? (
              <Image src={b.cover_image_url} alt="" fill className="object-cover" sizes="(max-width:1024px) 100vw, 70vw" />
            ) : (
              <div className="absolute inset-0 bg-gradient-to-br from-brand-600 via-primary-600 to-navy-900" aria-hidden />
            )}
            {b.logo_url && (
              <div className="absolute bottom-4 left-4 size-24 overflow-hidden rounded-full border-4 border-white bg-white shadow-lg md:size-28">
                <img src={b.logo_url} alt={`${b.name} logo`} className="size-full object-contain p-1.5" />
              </div>
            )}
          </div>

          <div className={b.logo_url ? "pt-4" : ""}>
            <div className="flex items-start justify-between gap-3">
              <div>
                <div className="flex items-center gap-2">
                  <h1 className="text-2xl font-extrabold text-navy-900 md:text-3xl">{b.name}</h1>
                  {b.verification_status === "verified" && hasVerifiedBadge === true && (<Badge tone="brand"><BadgeCheck className="size-3" /> Verified</Badge>)}
                </div>
                {b.tagline && <p className="mt-1 text-sm text-navy-600 md:text-base">{b.tagline}</p>}
                <div className="mt-2 flex flex-wrap items-center gap-3 text-sm text-navy-600">
                  {(b.category as any) && (<span className="rounded-full bg-primary-50 px-2.5 py-1 text-xs font-semibold text-primary-700">{(b.category as any).name}</span>)}
                  {reviewRows.length > 0 && <Stars rating={avgRating} reviewsLabel={String(reviewCount ?? reviewRows.length)} />}
                  {b.google_rating && (<span className="flex items-center gap-1 rounded-full bg-amber-50 px-2.5 py-1 text-xs font-semibold text-amber-700"><Star className="size-3.5" /> {Number(b.google_rating).toFixed(1)}{b.google_review_count ? ` (${b.google_review_count} Google reviews)` : ""}{b.google_maps_url && (<a href={b.google_maps_url} target="_blank" rel="noopener noreferrer" className="underline">Google</a>)}</span>)}
                  {loc && (<span className="flex items-center gap-1"><MapPin className="size-4 text-primary-600" aria-hidden />{[loc.city, loc.state_region, loc.country_code].filter(Boolean).join(", ")}</span>)}
                </div>
              </div>
            </div>

            <div className="mt-5">
              <ProfileActions businessId={b.id} slug={b.slug} phone={b.primary_phone} website={b.website} saved={isSaved} following={isFollowing} lat={loc?.latitude ?? null} lng={loc?.longitude ?? null} />
            </div>
'@

$newHero = @'
          <div className="-mx-4 overflow-hidden bg-white sm:mx-0 sm:rounded-2xl sm:border sm:border-line">
            <MapsStyleHeader
              name={b.name}
              logoUrl={b.logo_url}
              coverUrl={b.cover_image_url}
              verified={b.verification_status === "verified" && hasVerifiedBadge === true}
              categoryName={(b.category as any)?.name ?? null}
              city={loc?.city ?? null}
              stateRegion={loc?.state_region ?? null}
              rating={avgRating}
              reviewCount={reviewCount ?? reviewRows.length}
              googleRating={b.google_rating ? Number(b.google_rating) : null}
              googleReviewCount={b.google_review_count ? Number(b.google_review_count) : null}
            />
            <div className="px-4 pt-4 pb-2">
              <ProfileActions businessId={b.id} slug={b.slug} phone={b.primary_phone} website={b.website} saved={isSaved} following={isFollowing} lat={loc?.latitude ?? null} lng={loc?.longitude ?? null} />
            </div>
'@

if ($page.Contains($oldHero)) {
  $page = $page.Replace($oldHero, $newHero)
  Write-Host "hero replaced"
} else {
  Write-Host "WARN: exact hero block not found - trying regex"
  $page = [regex]::Replace($page, '(?s)<div className="relative h-40 overflow-hidden rounded-xl bg-navy-900 md:h-60">.*?<div className="mt-5">\s*<ProfileActions[^/]*/>\s*</div>', $newHero, 1)
  Write-Host "hero regex applied"
}

# Close the extra div that used to wrap keywords (old structure had an open div)
# Keywords block stays; we only need to close MapsStyle card if keywords follow
# Leave keywords as-is under the actions.

# --- PHOTOS ---
if ($page -match 'BusinessGallery images=\{galleryImages\}') {
  $page = [regex]::Replace(
    $page,
    '(?s)\{galleryImages\.length > 0 && \(\s*<section>\s*<h2[^>]*>Photos</h2>\s*<BusinessGallery images=\{galleryImages\} />\s*</section>\s*\)\}',
    '{galleryImages.length > 0 && (<MapsStylePhotos images={galleryImages} />)}',
    1
  )
  Write-Host "photos wired"
} else {
  Write-Host "photos already updated or pattern missing"
}

# --- HOURS -> MapsStyleInfoHours ---
if ($page -match 'Hours</h2>') {
  $page = [regex]::Replace(
    $page,
    '(?s)\{hours\.length > 0 && \(\s*<section>\s*<h2 className="mb-3 flex items-center gap-1 text-sm font-extrabold text-navy-900"><Clock className="size-4 text-primary-600" /> Hours</h2>.*?</section>\s*\)\}',
    '<MapsStyleInfoHours verified={b.verification_status === "verified" && hasVerifiedBadge === true} claimStatus={b.claim_status ?? null} hours={hours} />',
    1
  )
  Write-Host "hours wired"
} else {
  Write-Host "hours already updated or pattern missing"
}

[IO.File]::WriteAllText($full, $page, $utf8)
Write-Host "wrote page.tsx"

git add $path
git status --short
git commit -m "feat(profile): full Maps-style hero, photos, info hours"
if ($LASTEXITCODE -eq 0) {
  git push
  Write-Host ""
  Write-Host "DONE. Pushed. Open a business profile on mobile to check the mockup match."
} else {
  Write-Host "Commit failed or nothing to commit. Check git status."
}