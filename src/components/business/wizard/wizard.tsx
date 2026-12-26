"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { CheckCircle2, CreditCard, MapPin, Search, Sparkles, X } from "lucide-react";
import { Button, Card, Field, Input, Select, Spinner, Textarea } from "@/components/ui";
import { useToast } from "@/components/toast";
import { checkSlugAvailability, submitBusiness, saveDraft, getListingFee } from "@/lib/business/actions";
import type { ActionState } from "@/lib/validation";
import { createClient } from "@/lib/supabase/client";
import { isValidSlug, slugify } from "@/lib/slug";
import { cn, looksLikeUrl, normalizeUrl, normalizeWhatsAppUrl } from "@/lib/utils";
import { CountrySelect } from "@/components/geo/country-select";
import { GeoInput } from "@/components/geo/geo-input";
import { AddressAutocomplete } from "@/components/geo/address-autocomplete";
import { LocationPicker } from "@/components/map/location-picker";
import type { AddressSuggestion } from "@/lib/geo/types";

const STEPS = [
  { n: 1, label: "Basic Info", icon: Sparkles },
  { n: 2, label: "Location", icon: MapPin },
  { n: 3, label: "SEO & Discovery", icon: Search },
  { n: 4, label: "Payment", icon: CreditCard },
];

type HoursRow = { weekday: number; opensAt: string; closesAt: string; isClosed: boolean };
const DAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

function defaultHours(): HoursRow[] {
  return DAYS.map((_, i) => ({
    weekday: i,
    opensAt: i === 0 ? "10:00" : "09:00",
    closesAt: "18:00",
    isClosed: i === 0,
  }));
}

type Category = { id: string; name: string };

// Media is uploaded straight to Supabase Storage from the browser. The wizard only
// keeps small references (path + public URL) so drafts and the submit server action
// stay far below the Next.js server-action body limit (1 MB by default).
type MediaItem = { name: string; type: string; kind: "image" | "video"; url: string; path: string };

const MAX_IMAGE_BYTES = 5 * 1024 * 1024;
const MAX_VIDEO_BYTES = 25 * 1024 * 1024;
const BUCKET = "business-media";

function formatMoney(amount: number, currency: string) {
  try {
    return new Intl.NumberFormat(undefined, {
      style: "currency",
      currency,
      maximumFractionDigits: 2,
    }).format(amount);
  } catch {
    return `${currency} ${amount.toLocaleString()}`;
  }
}

function toMediaItem(v: unknown): MediaItem | null {
  if (!v || typeof v !== "object") return null;
  const m = v as Record<string, unknown>;
  if (typeof m.url !== "string" || typeof m.path !== "string") return null;
  const name = typeof m.name === "string" ? m.name : "media";
  const type = typeof m.type === "string" ? m.type : "image/jpeg";
  return { name, type, kind: type.startsWith("video/") ? "video" : "image", url: m.url, path: m.path };
}

function toMediaList(v: unknown): MediaItem[] {
  if (!Array.isArray(v)) return [];
  return v.map(toMediaItem).filter((m): m is MediaItem => m !== null);
}

type SaveStatus = "idle" | "saving" | "saved" | "error";

export function SubmissionWizard({
  draftId,
  categories,
  initialPayload,
}: {
  draftId: string;
  categories: Category[];
  initialPayload: any;
}) {
  const [step, setStep] = useState(1);
  const [state, setState] = useState<ActionState>({ ok: false, message: null, error: null });
  const [paying, setPaying] = useState(false);
  const [saveStatus, setSaveStatus] = useState<SaveStatus>("idle");
  const [lastSavedAt, setLastSavedAt] = useState<string | null>(null);
  const [uploadingCount, setUploadingCount] = useState(0);
  const [slugState, setSlugState] = useState<{ available: boolean | null; suggested?: string }>({ available: null });
  const [profilePicture, setProfilePicture] = useState<MediaItem | null>(() => toMediaItem(initialPayload?.media?.profilePicture));
  const [banner, setBanner] = useState<MediaItem | null>(() => toMediaItem(initialPayload?.media?.banner));
  const [storefront, setStorefront] = useState<MediaItem[]>(() => toMediaList(initialPayload?.media?.storefront));
  const [fee, setFee] = useState<{ amount: number; currency: string } | null>(null);
  const [feeError, setFeeError] = useState<string | null>(null);
  const [feeLoading, setFeeLoading] = useState(false);
  const [feeAttempt, setFeeAttempt] = useState(0);
  const { push } = useToast();

  const lastSavedJson = useRef<string | null>(null);
  const saveInFlight = useRef(false);
  const saveErrorShown = useRef(false);

  const [form, setForm] = useState(() => ({
    step1: {
      name: initialPayload?.step1?.name ?? "",
      categoryId: initialPayload?.step1?.categoryId ?? categories[0]?.id ?? "",
      phone: initialPayload?.step1?.phone ?? "",
      website: initialPayload?.step1?.website ?? "",
      description: initialPayload?.step1?.description ?? "",
      tagline: initialPayload?.step1?.tagline ?? "",
      slug: initialPayload?.step1?.slug ?? "",
      subcategories: Array.isArray(initialPayload?.step1?.subcategories) ? initialPayload.step1.subcategories : [],
      customSubcategories: Array.isArray(initialPayload?.step1?.customSubcategories) ? initialPayload.step1.customSubcategories : [],
      services: Array.isArray(initialPayload?.step1?.services) ? initialPayload.step1.services : [],
      specializations: Array.isArray(initialPayload?.step1?.specializations) ? initialPayload.step1.specializations : [],
    },
    step2: {
      locationName: initialPayload?.step2?.locationName ?? "",
      countryCode: initialPayload?.step2?.countryCode ?? "NG",
      stateRegion: initialPayload?.step2?.stateRegion ?? "",
      city: initialPayload?.step2?.city ?? "",
      district: initialPayload?.step2?.district ?? "",
      addressLine1: initialPayload?.step2?.addressLine1 ?? "",
      addressLine2: initialPayload?.step2?.addressLine2 ?? "",
      postalCode: initialPayload?.step2?.postalCode ?? "",
      latitude: initialPayload?.step2?.latitude ?? "",
      longitude: initialPayload?.step2?.longitude ?? "",
      formattedAddress: initialPayload?.step2?.formattedAddress ?? "",
      placeId: initialPayload?.step2?.placeId ?? "",
      locationSource: initialPayload?.step2?.locationSource ?? "manual",
      locationAccuracy: initialPayload?.step2?.locationAccuracy ?? "",
    },    step3: {
      keywords: initialPayload?.step3?.keywords ?? "",
      metaDescription: initialPayload?.step3?.metaDescription ?? "",
      facebook: initialPayload?.step3?.facebook ?? "",
      instagram: initialPayload?.step3?.instagram ?? "",
      twitter: initialPayload?.step3?.twitter ?? "",
      linkedin: initialPayload?.step3?.linkedin ?? "",
      whatsapp: initialPayload?.step3?.whatsapp ?? "",
    },
    hours: (initialPayload?.hours as HoursRow[] | undefined) ?? defaultHours(),
  }));

  // Pin ?draft=<id> in the URL so refreshing or reopening this page resumes the SAME draft.
  useEffect(() => {
    const u = new URL(window.location.href);
    if (u.searchParams.get("draft") !== draftId) {
      u.searchParams.set("draft", draftId);
      window.history.replaceState(null, "", u.toString());
    }
  }, [draftId]);

  useEffect(() => {
    if (form.step1.name && !form.step1.slug) {
      setForm((f) => ({ ...f, step1: { ...f.step1, slug: slugify(f.step1.name) } }));
    }
  }, [form.step1.name, form.step1.slug]);

  useEffect(() => {
    const s = form.step1.slug;
    if (!isValidSlug(s)) {
      setSlugState({ available: null });
      return;
    }
    setSlugState({ available: null });
    const t = setTimeout(async () => {
      try {
        const r = await checkSlugAvailability(s);
        setSlugState({ available: r.available, suggested: r.suggested });
      } catch {
        setSlugState({ available: null });
      }
    }, 400);
    return () => clearTimeout(t);
  }, [form.step1.slug]);

  // Small payload: form fields + uploaded media references (no base64 blobs).
  const payloadJson = JSON.stringify({ ...form, media: { profilePicture, banner, storefront } });

  // Debounced autosave with honest status + automatic retry on failure.
  useEffect(() => {
    if (payloadJson === lastSavedJson.current || saveInFlight.current) return;
    const delay = saveStatus === "error" ? 4000 : 1200;
    const t = setTimeout(async () => {
      saveInFlight.current = true;
      setSaveStatus("saving");
      try {
        const fd = new FormData();
        fd.set("draftId", draftId);
        fd.set("payload", payloadJson);
        const r = await saveDraft({ ok: false, message: null, error: null }, fd);
        if (r.ok) {
          lastSavedJson.current = payloadJson;
          saveErrorShown.current = false;
          setLastSavedAt(new Date().toLocaleTimeString());
          setSaveStatus("saved");
        } else {
          setSaveStatus("error");
          if (!saveErrorShown.current) {
            push(r.error || "Draft could not be saved.", "error");
            saveErrorShown.current = true;
          }
        }
      } catch {
        setSaveStatus("error");
        if (!saveErrorShown.current) {
          push("Draft could not be saved. Check your connection.", "error");
          saveErrorShown.current = true;
        }
      } finally {
        saveInFlight.current = false;
      }
    }, delay);
    return () => clearTimeout(t);
  }, [payloadJson, draftId, push, saveStatus]);

  // Warn before closing the tab while uploads or unsaved edits are pending.
  useEffect(() => {
    const handler = (e: BeforeUnloadEvent) => {
      if (uploadingCount > 0 || payloadJson !== lastSavedJson.current) {
        e.preventDefault();
        e.returnValue = "";
      }
    };
    window.addEventListener("beforeunload", handler);
    return () => window.removeEventListener("beforeunload", handler);
  }, [payloadJson, uploadingCount]);

  useEffect(() => {
    if (step !== 4) return;
    let cancelled = false;
    (async () => {
      setFeeLoading(true);
      setFeeError(null);
      setFee(null);
      try {
        const r = await getListingFee(form.step2.countryCode || "NG");
        if (cancelled) return;
        setFeeLoading(false);
        if (!r.ok || r.amount == null || !r.currency) {
          setFeeError(r.error || "Could not load listing fee.");
          return;
        }
        setFee({ amount: r.amount, currency: r.currency });
      } catch {
        if (cancelled) return;
        setFeeLoading(false);
        setFeeError("Could not load the listing fee. Check your connection and retry.");
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [step, form.step2.countryCode, feeAttempt]);

  function set<K extends keyof typeof form>(
    k: K,
    v: (typeof form)[K] | ((prev: (typeof form)[K]) => (typeof form)[K])
  ) {
    setForm((f) => ({ ...f, [k]: typeof v === "function" ? (v as (prev: any) => any)(f[k]) : v }));
  }

  // Uploads go browser -> Supabase Storage (RLS: first folder must be the user's id).
  const uploadMedia = useCallback(
    async (file: File): Promise<MediaItem> => {
      setUploadingCount((c) => c + 1);
      try {
        const supabase = createClient();
        const {
          data: { user },
          error: userError,
        } = await supabase.auth.getUser();
        if (userError || !user) throw new Error("Please sign in again before uploading media.");
        const ext = file.name.split(".").pop()?.replace(/[^a-z0-9]/gi, "") || "bin";
        const safe = file.name.replace(/[^a-zA-Z0-9._-]/g, "_").slice(0, 60);
        const path = `${user.id}/drafts/${draftId}/${Date.now()}_${Math.random().toString(36).slice(2, 8)}_${safe}.${ext}`;
        const { error } = await supabase.storage.from(BUCKET).upload(path, file, {
          contentType: file.type || "application/octet-stream",
          cacheControl: "31536000",
          upsert: false,
        });
        if (error) throw new Error(error.message);
        const { data } = supabase.storage.from(BUCKET).getPublicUrl(path);
        return {
          name: file.name,
          type: file.type,
          kind: file.type.startsWith("video/") ? "video" : "image",
          url: data.publicUrl,
          path,
        };
      } finally {
        setUploadingCount((c) => c - 1);
      }
    },
    [draftId]
  );

  const mediaReady =
    !!profilePicture && !!banner && storefront.length >= 3 && storefront.length <= 5;

  async function onPay() {
    setState({ ok: false, message: null, error: null });
    if (uploadingCount > 0) {
      setState({ ok: false, message: null, error: "Please wait for your media uploads to finish." });
      return;
    }
    if (!mediaReady) {
      setState({
        ok: false,
        message: null,
        error: "Add a profile picture, banner, and 3-5 storefront photos/videos before paying.",
      });
      setStep(1);
      return;
    }
    setPaying(true);
    try {
      // Flush the draft first so nothing is lost even if checkout cannot start.
      try {
        const draftFd = new FormData();
        draftFd.set("draftId", draftId);
        draftFd.set("payload", payloadJson);
        const saved = await saveDraft({ ok: false, message: null, error: null }, draftFd);
        if (saved.ok) {
          lastSavedJson.current = payloadJson;
          setLastSavedAt(new Date().toLocaleTimeString());
          setSaveStatus("saved");
        }
      } catch {
        // Non-fatal: the submit payload below still carries everything.
      }

      // Normalize links here too (mobile keyboards often skip blur): "myshop.com" -> "https://myshop.com".
      const normalizedForm = {
        ...form,
        step1: { ...form.step1, website: normalizeUrl(form.step1.website) },
        step3: {
          ...form.step3,
          facebook: normalizeUrl(form.step3.facebook),
          instagram: normalizeUrl(form.step3.instagram),
          twitter: normalizeUrl(form.step3.twitter),
          linkedin: normalizeUrl(form.step3.linkedin),
          whatsapp: normalizeWhatsAppUrl(form.step3.whatsapp),
        },
      };
      setForm(normalizedForm);

      const fd = new FormData();
      fd.set("draftId", draftId);
      fd.set(
        "payload",
        JSON.stringify({
          ...normalizedForm,
          media: { profilePicture, banner, storefront },
          logoFile: profilePicture,
          bannerFile: banner,
          storefrontFiles: storefront,
        })
      );
      const r = await submitBusiness({ ok: false, message: null, error: null }, fd);
      setState(r);
      if (r.ok && r.paymentUrl) {
        window.location.assign(r.paymentUrl);
        return;
      }
      if (r.error) {
        push(r.error, "error");
        // Jump back to the step that contains the invalid field so it can be fixed.
        if (r.errorStep && r.errorStep >= 1 && r.errorStep <= 3) setStep(r.errorStep);
      }
      if (r.message && r.ok) push(r.message, "success");
    } catch (e) {
      const detail = e instanceof Error ? e.message : "Unexpected error while starting checkout.";
      setState({
        ok: false,
        message: null,
        error: `${detail} Your draft is saved - press "Continue & pay" to retry.`,
      });
      push("Could not start checkout. Your progress is saved.", "error");
    } finally {
      setPaying(false);
    }
  }

  const normalizedWebsite = normalizeUrl(String(form.step1.website ?? ""));
  const websiteOk = !normalizedWebsite || looksLikeUrl(normalizedWebsite);
  const nextDisabled =
    step === 1
      ? !form.step1.name || !form.step1.slug || slugState.available === false || !mediaReady || uploadingCount > 0 || !websiteOk || !form.step1.description.trim()
      : step === 2
        ? !form.step2.locationName || !form.step2.city || !form.step2.countryCode || !form.step2.latitude || !form.step2.longitude
        : false;

  return (
    <Card className="overflow-hidden">
      <div className="border-b border-line bg-soft px-4 py-3 md:px-6">
        <ol className="flex items-center gap-1 md:gap-2">
          {STEPS.map((s, i) => {
            const Icon = s.icon;
            const active = step === s.n;
            const done = step > s.n;
            return (
              <li key={s.n} className="flex flex-1 items-center gap-1">
                <span
                  className={cn(
                    "flex h-8 w-8 items-center justify-center rounded-full text-xs font-bold",
                    done
                      ? "bg-green-600 text-white"
                      : active
                        ? "bg-primary-600 text-white"
                        : "bg-white text-navy-600 ring-1 ring-line"
                  )}
                >
                  {done ? <CheckCircle2 className="size-4" /> : s.n}
                </span>
                <span
                  className={cn(
                    "hidden text-xs font-semibold md:inline",
                    active ? "text-primary-700" : "text-navy-600"
                  )}
                >
                  <Icon className="mr-1 inline size-3.5" />
                  {s.label}
                </span>
                {i < STEPS.length - 1 && (
                  <span className="mx-1 h-px flex-1 bg-line md:mx-2" aria-hidden />
                )}
              </li>
            );
          })}
        </ol>
      </div>

      <div className="space-y-5 p-4 md:p-6">
        {step === 1 && (
          <Step1
            form={form.step1}
            set={(v) => set("step1", v)}
            categories={categories}
            profilePicture={profilePicture}
            onProfilePicture={setProfilePicture}
            banner={banner}
            onBanner={setBanner}
            storefront={storefront}
            onStorefront={setStorefront}
            slugState={slugState}
            push={push}
            upload={uploadMedia}
            uploading={uploadingCount > 0}
          />
        )}
        {step === 2 && (
          <Step2
            form={form.step2}
            set={(v) => set("step2", v)}
            businessName={form.step1.name}
          />
        )}
        {step === 3 && (
          <Step3
            form={form.step3}
            set={(v) => set("step3", v)}
            hours={form.hours}
            setHours={(v) => set("hours", v)}
          />
        )}
        {step === 4 && (
          <Step4
            businessName={form.step1.name}
            countryCode={form.step2.countryCode}
            city={form.step2.city}
            fee={fee}
            feeError={feeError}
            feeLoading={feeLoading}
            paying={paying}
            onPay={onPay}
            onRetryFee={() => setFeeAttempt((n) => n + 1)}
          />
        )}

        {state.error && (
          <p role="alert" className="rounded-lg bg-red-50 p-3 text-sm text-red-700">
            {state.error}
          </p>
        )}
        {state.message && (
          <p role="status" className="rounded-lg bg-green-50 p-3 text-sm text-green-700">
            {state.message}
          </p>
        )}

        <div className="flex flex-wrap items-center justify-between gap-2 border-t border-line pt-4">
          <p className="text-xs text-navy-600" aria-live="polite">
            {saveStatus === "saving" && (
              <span className="inline-flex items-center gap-1.5">
                <Spinner className="size-3" /> Saving draft...
              </span>
            )}
            {saveStatus === "saved" && (
              <>Draft saved{lastSavedAt ? ` at ${lastSavedAt}` : ""}. You can close this page and resume later.</>
            )}
            {saveStatus === "error" && (
              <span className="font-semibold text-red-600">
                Draft NOT saved - check your connection. Retrying automatically...
              </span>
            )}
            {saveStatus === "idle" && <>Draft auto-saves to your account as you type.</>}
          </p>
          <div className="flex gap-2">
            {step > 1 && (
              <Button type="button" variant="outline" onClick={() => setStep(step - 1)} disabled={paying}>
                Back
              </Button>
            )}
            {step < 4 && (
              <Button
                type="button"
                variant="primary"
                onClick={() => setStep(step + 1)}
                disabled={nextDisabled}
              >
                Next
              </Button>
            )}
          </div>
        </div>
      </div>
    </Card>
  );
}

function Step4({
  businessName,
  countryCode,
  city,
  fee,
  feeError,
  feeLoading,
  paying,
  onPay,
  onRetryFee,
}: {
  businessName: string;
  countryCode: string;
  city: string;
  fee: { amount: number; currency: string } | null;
  feeError: string | null;
  feeLoading: boolean;
  paying: boolean;
  onPay: () => void;
  onRetryFee: () => void;
}) {
  return (
    <div className="space-y-4">
      <h2 className="text-lg font-extrabold text-navy-900">Confirm &amp; pay listing fee</h2>
      <p className="text-sm text-navy-700">
        You are about to list <strong>{businessName || "your business"}</strong>
        {city ? (
          <>
            {" "}
            in <strong>{city}</strong>
          </>
        ) : null}
        . This is a <strong>one-time listing fee</strong> for your location ({countryCode}). After
        payment you will return to <strong>My Businesses</strong> to track review status.
      </p>

      <div className="rounded-xl border border-line bg-soft p-4">
        {feeLoading && (
          <div className="flex items-center gap-2 text-sm text-navy-700">
            <Spinner /> Loading listing fee...
          </div>
        )}
        {!feeLoading && feeError && (
          <div className="space-y-2">
            <p className="text-sm text-red-700" role="alert">
              {feeError}
            </p>
            <Button type="button" variant="outline" size="sm" onClick={onRetryFee}>
              Retry
            </Button>
          </div>
        )}
        {!feeLoading && fee && (
          <div className="space-y-1">
            <p className="text-xs font-semibold uppercase tracking-wide text-navy-600">Amount to pay</p>
            <p className="text-3xl font-extrabold text-navy-900">
              {formatMoney(fee.amount, fee.currency)}
            </p>
          </div>
        )}
      </div>

      <Button
        type="button"
        variant="primary"
        className="w-full sm:w-auto"
        disabled={paying || feeLoading || !fee || !!feeError}
        onClick={onPay}
      >
        {paying ? (
          <>
            <Spinner /> Redirecting to payment...
          </>
        ) : (
          <>
            <CreditCard className="size-4" /> Continue &amp; pay
            {fee ? ` ${formatMoney(fee.amount, fee.currency)}` : ""}
          </>
        )}
      </Button>
    </div>
  );
}

function Step1({
  form,
  set,
  categories,
  profilePicture,
  onProfilePicture,
  banner,
  onBanner,
  storefront,
  onStorefront,
  slugState,
  push,
  upload,
  uploading,
}: {
  form: any;
  set: (v: any) => void;
  categories: Category[];
  profilePicture: MediaItem | null;
  onProfilePicture: (v: MediaItem | null) => void;
  banner: MediaItem | null;
  onBanner: (v: MediaItem | null) => void;
  storefront: MediaItem[];
  onStorefront: (v: MediaItem[]) => void;
  slugState: { available: boolean | null; suggested?: string };
  push: (msg: string, tone?: "success" | "error" | "info") => void;
  upload: (file: File) => Promise<MediaItem>;
  uploading: boolean;
}) {
  const [availableSubcategories, setAvailableSubcategories] = useState<{ id: string; name: string }[]>([]);
  const [availableServices, setAvailableServices] = useState<{ id: string; name: string }[]>([]);
  const [taxonomyLoading, setTaxonomyLoading] = useState(false);
  const [serviceLoading, setServiceLoading] = useState(false);
  const [newSubcategory, setNewSubcategory] = useState("");
  const [newService, setNewService] = useState("");
  const [newSpecialization, setNewSpecialization] = useState("");

  useEffect(() => {
    let cancelled = false;
    if (!form.categoryId) {
      setAvailableSubcategories([]);
      return;
    }
    (async () => {
      setTaxonomyLoading(true);
      const supabase = createClient();
      const { data, error } = await supabase
        .from("business_subcategories")
        .select("id,name")
        .eq("category_id", form.categoryId)
        .order("sort_order");
      if (!cancelled) {
        setAvailableSubcategories(error ? [] : (data ?? []));
        setTaxonomyLoading(false);
        if (error) push("Could not load subcategories: " + error.message, "error");
      }
    })();
    return () => { cancelled = true; };
  }, [form.categoryId, push]);

  useEffect(() => {
    let cancelled = false;
    const selected = Array.isArray(form.subcategories) ? form.subcategories : [];
    if (!selected.length) {
      setAvailableServices([]);
      return;
    }
    (async () => {
      setServiceLoading(true);
      const supabase = createClient();
      const { data, error } = await supabase
        .from("service_presets")
        .select("id,name")
        .in("subcategory_id", selected)
        .order("name");
      if (!cancelled) {
        setAvailableServices(error ? [] : (data ?? []));
        setServiceLoading(false);
        if (error) push("Could not load services: " + error.message, "error");
      }
    })();
    return () => { cancelled = true; };
  }, [form.subcategories, push]);

  function toggleTaxonomy(field: "subcategories" | "services" | "specializations", value: string) {
    const current = Array.isArray(form[field]) ? form[field] : [];
    set({ ...form, [field]: current.includes(value) ? current.filter((v: string) => v !== value) : [...current, value] });
  }

  function addCustomValue(field: "customSubcategories" | "services" | "specializations", value: string, clear: (v: string) => void) {
    const clean = value.trim();
    if (!clean) return;
    const current = Array.isArray(form[field]) ? form[field] : [];
    if (!current.some((v: string) => v.toLowerCase() === clean.toLowerCase())) {
      set({ ...form, [field]: [...current, clean] });
    }
    clear("");
  }

  async function pickImage(
    file: File | undefined,
    setter: (v: MediaItem | null) => void,
    label: string
  ) {
    if (!file) return;
    if (!file.type.startsWith("image/")) {
      push(`${label} must be an image`, "error");
      return;
    }
    if (file.size > MAX_IMAGE_BYTES) {
      push(`${label} must be under 5MB`, "error");
      return;
    }
    try {
      setter(await upload(file));
      push(`${label} uploaded`, "success");
    } catch (e) {
      push(`${label} upload failed: ${e instanceof Error ? e.message : "please try again"}`, "error");
    }
  }

  async function addStorefront(files: FileList | null) {
    if (!files?.length) return;
    const next = [...storefront];
    for (const file of Array.from(files)) {
      if (next.length >= 5) {
        push("Maximum 5 storefront media items", "error");
        break;
      }
      const isImage = file.type.startsWith("image/");
      const isVideo = file.type.startsWith("video/");
      if (!isImage && !isVideo) {
        push(`${file.name}: only images or videos`, "error");
        continue;
      }
      if (isImage && file.size > MAX_IMAGE_BYTES) {
        push(`${file.name}: images max 5MB`, "error");
        continue;
      }
      if (isVideo && file.size > MAX_VIDEO_BYTES) {
        push(`${file.name}: videos max 25MB`, "error");
        continue;
      }
      try {
        next.push(await upload(file));
        onStorefront([...next]);
      } catch (e) {
        push(`${file.name}: upload failed - ${e instanceof Error ? e.message : "please try again"}`, "error");
      }
    }
    onStorefront(next);
  }

  return (
    <div className="space-y-4">
      <h2 className="text-lg font-extrabold text-navy-900">Basic information</h2>
      <div className="grid gap-4 md:grid-cols-2">
        <Field label="Business name" htmlFor="name">
          <Input
            id="name"
            required
            maxLength={120}
            value={form.name}
            onChange={(e) => set({ ...form, name: e.target.value })}
          />
        </Field>
        <Field label="Category" htmlFor="categoryId">
          <Select
            id="categoryId"
            required
            value={form.categoryId}
            onChange={(e) => set({ ...form, categoryId: e.target.value, subcategories: [], customSubcategories: [], services: [], specializations: [] })}
          >
            {categories.map((c) => (
              <option key={c.id} value={c.id}>
                {c.name}
              </option>
            ))}
          </Select>
        </Field>
        <div className="md:col-span-2 space-y-5 rounded-xl border border-slate-200 p-4">
          <div>
            <h3 className="font-bold text-navy-900">Subcategories</h3>
            <p className="mb-3 text-sm text-slate-500">Select all that describe this business.</p>
            {taxonomyLoading ? <p className="text-sm text-slate-500">Loading subcategories...</p> : (
              <div className="grid gap-2 sm:grid-cols-2">
                {availableSubcategories.map((item) => (
                  <label key={item.id} className="flex cursor-pointer items-center gap-2 rounded-lg border border-slate-200 p-3">
                    <input type="checkbox" checked={(form.subcategories ?? []).includes(item.id)} onChange={() => toggleTaxonomy("subcategories", item.id)} className="h-4 w-4 accent-blue-600" />
                    <span>{item.name}</span>
                  </label>
                ))}
              </div>
            )}
            {!taxonomyLoading && availableSubcategories.length === 0 && <p className="text-sm text-slate-500">No preset subcategories are available for this category yet.</p>}
            <div className="mt-3 flex gap-2">
              <Input value={newSubcategory} onChange={(e) => setNewSubcategory(e.target.value)} placeholder="Add another subcategory" />
              <Button type="button" onClick={() => addCustomValue("customSubcategories", newSubcategory, setNewSubcategory)}>Add</Button>
            </div>
            {(form.customSubcategories ?? []).map((item: string) => (
              <label key={item} className="mt-2 flex items-center gap-2 text-sm">
                <input type="checkbox" checked onChange={() => set({ ...form, customSubcategories: form.customSubcategories.filter((v: string) => v !== item) })} className="h-4 w-4 accent-blue-600" />
                {item} <span className="text-slate-400">(custom)</span>
              </label>
            ))}
          </div>

          <div className="border-t border-slate-200 pt-4">
            <h3 className="font-bold text-navy-900">Services offered</h3>
            <p className="mb-3 text-sm text-slate-500">Choose multiple services or add your own.</p>
            {serviceLoading ? <p className="text-sm text-slate-500">Loading services...</p> : (
              <div className="grid gap-2 sm:grid-cols-2">
                {availableServices.map((item) => (
                  <label key={item.id} className="flex cursor-pointer items-center gap-2 rounded-lg border border-slate-200 p-3">
                    <input type="checkbox" checked={(form.services ?? []).includes(item.name)} onChange={() => toggleTaxonomy("services", item.name)} className="h-4 w-4 accent-blue-600" />
                    <span>{item.name}</span>
                  </label>
                ))}
              </div>
            )}
            <div className="mt-3 flex gap-2">
              <Input value={newService} onChange={(e) => setNewService(e.target.value)} placeholder="Add another service" />
              <Button type="button" onClick={() => addCustomValue("services", newService, setNewService)}>Add</Button>
            </div>
            {(form.services ?? []).filter((item: string) => !availableServices.some((preset) => preset.name === item)).map((item: string) => (
              <label key={item} className="mt-2 flex items-center gap-2 text-sm">
                <input type="checkbox" checked onChange={() => toggleTaxonomy("services", item)} className="h-4 w-4 accent-blue-600" />
                {item} <span className="text-slate-400">(custom)</span>
              </label>
            ))}
          </div>

          <div className="border-t border-slate-200 pt-4">
            <h3 className="font-bold text-navy-900">Specializations</h3>
            <p className="mb-3 text-sm text-slate-500">Add as many specializations as you need.</p>
            <div className="flex gap-2">
              <Input value={newSpecialization} onChange={(e) => setNewSpecialization(e.target.value)} placeholder="e.g. Wedding catering, Industrial maintenance" />
              <Button type="button" onClick={() => addCustomValue("specializations", newSpecialization, setNewSpecialization)}>Add</Button>
            </div>
            {(form.specializations ?? []).map((item: string) => (
              <label key={item} className="mt-2 flex items-center gap-2 text-sm">
                <input type="checkbox" checked onChange={() => toggleTaxonomy("specializations", item)} className="h-4 w-4 accent-blue-600" />
                {item}
              </label>
            ))}
          </div>
        </div>
        <Field label="Primary phone" htmlFor="phone">
          <Input
            id="phone"
            type="tel"
            maxLength={30}
            value={form.phone}
            onChange={(e) => set({ ...form, phone: e.target.value })}
          />
        </Field>
        <Field
          label="Website (optional)"
          htmlFor="website"
          error={
            normalizeUrl(String(form.website ?? "")) && !looksLikeUrl(normalizeUrl(String(form.website ?? "")))
              ? "Enter a valid URL, e.g. https://yourbusiness.com (or leave it empty)"
              : null
          }
        >
          <Input
            id="website"
            type="url"
            value={form.website}
            onChange={(e) => set({ ...form, website: e.target.value })}
            onBlur={(e) => set({ ...form, website: normalizeUrl(e.target.value) })}
            placeholder="https://yourbusiness.com"
          />
        </Field>
      </div>

      <Field label="Tagline (optional)" htmlFor="tagline">
        <Input
          id="tagline"
          maxLength={140}
          value={form.tagline}
          onChange={(e) => set({ ...form, tagline: e.target.value })}
          placeholder="Short description shown in search results"
        />
      </Field>

      <Field label="Description (required)" htmlFor="description">
        <Textarea
          id="description"
          rows={4}
          maxLength={2000}
          value={form.description}
          onChange={(e) => set({ ...form, description: e.target.value })}
        />
      </Field>

      <Field label="Public URL preview" htmlFor="slug">
        <div className="flex items-center rounded-lg border border-line bg-white px-3 text-sm">
          <span className="shrink-0 text-navy-600">orizzonsearch.com/</span>
          <Input
            id="slug"
            required
            value={form.slug}
            onChange={(e) => set({ ...form, slug: slugify(e.target.value) })}
            className="h-11 border-0 px-0 focus:ring-0"
          />
        </div>
        {form.slug && slugState.available === true && (
          <p className="mt-1 text-xs text-green-700">Available</p>
        )}
        {form.slug && slugState.available === false && (
          <p className="mt-1 text-xs text-red-600">
            Taken{slugState.suggested ? ". Suggested: " : ""}
            {slugState.suggested && (
              <button
                type="button"
                onClick={() => set({ ...form, slug: slugState.suggested })}
                className="font-semibold text-primary-700"
              >
                {slugState.suggested}
              </button>
            )}
          </p>
        )}
      </Field>

      <div className="grid gap-4 md:grid-cols-2">
        <div>
          <p className="mb-1.5 text-sm font-medium text-navy-900">
            Profile picture <span className="text-red-600">*</span>
          </p>
          <p className="mb-2 text-xs text-navy-600">Square photo used as the business avatar.</p>
          <label
            className={cn(
              "grid aspect-square max-w-[180px] cursor-pointer place-items-center overflow-hidden rounded-lg border-2 border-dashed border-line bg-soft text-xs text-navy-600 hover:border-primary-600"
            )}
          >
            {profilePicture ? (
              <img src={profilePicture.url} alt="Profile" className="h-full w-full object-cover" />
            ) : (
              <span className="px-2 text-center">
                {uploading ? "Uploading..." : "Upload profile picture (PNG/JPG, max 5MB)"}
              </span>
            )}
            <input
              type="file"
              accept="image/*"
              hidden
              disabled={uploading}
              onChange={(e) => {
                void pickImage(e.target.files?.[0], onProfilePicture, "Profile picture");
                e.target.value = "";
              }}
            />
          </label>
        </div>
        <div>
          <p className="mb-1.5 text-sm font-medium text-navy-900">
            Profile banner <span className="text-red-600">*</span>
          </p>
          <p className="mb-2 text-xs text-navy-600">Wide cover image at the top of the business page.</p>
          <label
            className={cn(
              "grid h-36 w-full cursor-pointer place-items-center overflow-hidden rounded-lg border-2 border-dashed border-line bg-soft text-xs text-navy-600 hover:border-primary-600"
            )}
          >
            {banner ? (
              <img src={banner.url} alt="Banner" className="h-full w-full object-cover" />
            ) : (
              <span className="px-2 text-center">
                {uploading ? "Uploading..." : "Upload banner (PNG/JPG, max 5MB)"}
              </span>
            )}
            <input
              type="file"
              accept="image/*"
              hidden
              disabled={uploading}
              onChange={(e) => {
                void pickImage(e.target.files?.[0], onBanner, "Banner");
                e.target.value = "";
              }}
            />
          </label>
        </div>
      </div>

      <div>
        <p className="mb-1.5 text-sm font-medium text-navy-900">
          Storefront gallery <span className="text-red-600">*</span>
        </p>
        <p className="mb-2 text-xs text-navy-600">
          Add <strong>3 to 5</strong> photos or short videos of your storefront, products, or services.
          These appear on your public business page. Images max 5MB, videos max 25MB.
        </p>
        <div className="grid grid-cols-2 gap-2 sm:grid-cols-3 md:grid-cols-5">
          {storefront.map((m, i) => (
            <div key={m.path} className="relative aspect-square overflow-hidden rounded-lg border border-line bg-soft">
              {m.kind === "video" ? (
                <video src={m.url} className="h-full w-full object-cover" muted />
              ) : (
                <img src={m.url} alt="" className="h-full w-full object-cover" />
              )}
              <button
                type="button"
                className="absolute right-1 top-1 rounded-full bg-black/60 p-1 text-white"
                onClick={() => onStorefront(storefront.filter((_, j) => j !== i))}
                aria-label="Remove"
              >
                <X className="size-3.5" />
              </button>
              <span className="absolute bottom-1 left-1 rounded bg-black/50 px-1 text-[10px] text-white">
                {m.kind}
              </span>
            </div>
          ))}
          {storefront.length < 5 && (
            <label className="grid aspect-square cursor-pointer place-items-center rounded-lg border-2 border-dashed border-line bg-soft text-xs text-navy-600 hover:border-primary-600">
              <span className="px-2 text-center">{uploading ? "Uploading..." : "+ Add media"}</span>
              <input
                type="file"
                accept="image/*,video/*"
                multiple
                hidden
                disabled={uploading}
                onChange={(e) => {
                  void addStorefront(e.target.files);
                  e.target.value = "";
                }}
              />
            </label>
          )}
        </div>
        <p
          className={cn(
            "mt-2 text-xs font-semibold",
            uploading
              ? "text-navy-600"
              : storefront.length >= 3 && storefront.length <= 5
                ? "text-green-700"
                : "text-amber-700"
          )}
        >
          {uploading
            ? "Uploading media to secure storage..."
            : `${storefront.length}/5 selected (need 3-5 to continue)`}
        </p>
      </div>
    </div>
  );
}

function Step2({ form, set, businessName }: { form: any; set: (v: any) => void; businessName: string }) {
  const [regions, setRegions] = useState<{ code: string; name: string }[]>([]);
  const [cities, setCities] = useState<string[]>([]);
  const [reverseBusy, setReverseBusy] = useState(false);

  // States/provinces for the selected country (CDN-cached).
  useEffect(() => {
    let cancelled = false;
    setRegions([]);
    if (!form.countryCode) return;
    fetch(`/api/geo/regions?country=${form.countryCode}`)
      .then((r) => r.json())
      .then((j) => { if (!cancelled) setRegions(j.regions ?? []); })
      .catch(() => {});
    return () => { cancelled = true; };
  }, [form.countryCode]);

  // Cities when the region matches a known state/province; free text always works.
  useEffect(() => {
    let cancelled = false;
    setCities([]);
    const region = regions.find(
      (r) => r.name.toLowerCase() === String(form.stateRegion ?? "").trim().toLowerCase()
    );
    if (!form.countryCode || !region) return;
    fetch(`/api/geo/cities?country=${form.countryCode}&state=${encodeURIComponent(region.code)}`)
      .then((r) => r.json())
      .then((j) => { if (!cancelled) setCities((j.cities ?? []).map((c: { name: string }) => c.name)); })
      .catch(() => {});
    return () => { cancelled = true; };
  }, [form.countryCode, form.stateRegion, regions]);

  function applySuggestion(s: AddressSuggestion) {
    set({
      ...form,
      addressLine1: s.addressLine1 ?? s.name ?? form.addressLine1,
      district: s.district ?? form.district,
      city: s.city ?? form.city,
      stateRegion: s.stateRegion ?? form.stateRegion,
      postalCode: s.postalCode ?? form.postalCode,
      latitude: s.lat.toFixed(6),
      longitude: s.lng.toFixed(6),
      formattedAddress: s.label,
      placeId: s.placeId,
      locationSource: "osm",
      locationAccuracy: s.accuracy,
    });
  }

  async function onPick(lat: number, lng: number, source: "map" | "device") {
    set((prev: any) => ({
      ...prev,
      latitude: lat.toFixed(6),
      longitude: lng.toFixed(6),
      locationSource: source === "device" ? "device" : "manual",
      locationAccuracy: "rooftop",
    }));
    // Reverse-geocode: fill only fields the owner hasn't typed yet.
    setReverseBusy(true);
    try {
      const res = await fetch(`/api/geo/reverse?lat=${lat}&lng=${lng}`);
      const j = await res.json();
      const s: AddressSuggestion | null = j.result ?? null;
      if (s) {
        set((prev: any) => ({
          ...prev,
          addressLine1: prev.addressLine1 || s.addressLine1 || s.name || "",
          district: prev.district || s.district || "",
          city: prev.city || s.city || "",
          stateRegion: prev.stateRegion || s.stateRegion || "",
          postalCode: prev.postalCode || s.postalCode || "",
          formattedAddress: s.label,
          placeId: prev.placeId || s.placeId,
        }));
      }
    } catch { /* keep the coordinates even if reverse geocoding fails */ }
    finally { setReverseBusy(false); }
  }

  const latNum = form.latitude === "" ? null : Number(form.latitude);
  const lngNum = form.longitude === "" ? null : Number(form.longitude);

  return (
    <div className="space-y-4">
      <h2 className="text-lg font-extrabold text-navy-900">Location</h2>
      <Field label="Location name" htmlFor="locationName">
        <Input
          id="locationName" required maxLength={120}
          value={form.locationName}
          onChange={(e) => set({ ...form, locationName: e.target.value })}
          placeholder={businessName ? `e.g. ${businessName} - Lagos branch` : "e.g. Main branch"}
        />
      </Field>
      <div className="grid gap-4 md:grid-cols-3">
        <Field label="Country" htmlFor="countryCode">
          <CountrySelect
            id="countryCode"
            value={form.countryCode}
            onChange={(code) => set({ ...form, countryCode: code, stateRegion: "", city: "" })}
          />
        </Field>
        <Field label="State / province / region" htmlFor="stateRegion">
          <GeoInput
            id="stateRegion"
            value={form.stateRegion}
            onChange={(v) => set({ ...form, stateRegion: v, city: "" })}
            options={regions.map((r) => r.name)}
            placeholder="Type or pick"
          />
        </Field>
        <Field label="City / town" htmlFor="city">
          <GeoInput
            id="city" required
            value={form.city}
            onChange={(v) => set({ ...form, city: v })}
            options={cities}
            placeholder="Type or pick"
          />
        </Field>
      </div>
      <Field label="Street address" htmlFor="addressLine1">
        <AddressAutocomplete
          id="addressLine1"
          value={form.addressLine1}
          countryCode={form.countryCode}
          onChange={(v) => set({ ...form, addressLine1: v, placeId: "", locationSource: "manual" })}
          onSelect={applySuggestion}
        />
        <p className="mt-1 text-xs text-navy-600">
          Pick a suggestion to auto-fill the map pin, region and postal code - or type it manually.
        </p>
      </Field>
      <div className="grid gap-4 md:grid-cols-2">
        <Field label="Apartment / suite / building (optional)" htmlFor="addressLine2">
          <Input id="addressLine2" maxLength={200} value={form.addressLine2}
            onChange={(e) => set({ ...form, addressLine2: e.target.value })} />
        </Field>
        <Field label="District / neighbourhood (optional)" htmlFor="district">
          <Input id="district" maxLength={120} value={form.district}
            onChange={(e) => set({ ...form, district: e.target.value })} />
        </Field>
      </div>
      <Field label="Postal / ZIP code (optional)" htmlFor="postalCode">
        <Input id="postalCode" maxLength={20} value={form.postalCode}
          onChange={(e) => set({ ...form, postalCode: e.target.value })} className="md:max-w-[200px]" />
      </Field>
      <div>
        <p className="mb-1.5 text-sm font-medium text-navy-900">Business pin (required)</p>
        <p className="mb-2 text-xs text-navy-600">
          Drop the pin on your exact entrance - customers will use it for directions.
          {reverseBusy ? " Looking up address..." : ""}
        </p>
        <LocationPicker
          lat={Number.isFinite(latNum) ? latNum : null}
          lng={Number.isFinite(lngNum) ? lngNum : null}
          onPick={onPick}
          className="h-72"
        />
      </div>
      <details className="rounded-lg border border-line p-3">
        <summary className="cursor-pointer text-xs font-semibold text-navy-700">
          Advanced: enter GPS coordinates manually
        </summary>
        <div className="mt-3 grid gap-4 md:grid-cols-2">
          <Field label="Latitude" htmlFor="latitude">
            <Input id="latitude" type="number" step="any" value={form.latitude}
              onChange={(e) => set({ ...form, latitude: e.target.value, locationSource: "manual" })}
              placeholder="-90 to 90" />
          </Field>
          <Field label="Longitude" htmlFor="longitude">
            <Input id="longitude" type="number" step="any" value={form.longitude}
              onChange={(e) => set({ ...form, longitude: e.target.value, locationSource: "manual" })}
              placeholder="-180 to 180" />
          </Field>
        </div>
      </details>
      {form.formattedAddress && (
        <p className="rounded-lg bg-soft p-3 text-xs text-navy-700">
          <MapPin className="mr-1 inline size-3.5 text-primary-600" />
          {form.formattedAddress}
        </p>
      )}
    </div>
  );
}
function Step3({
  form,
  set,
  hours,
  setHours,
}: {
  form: any;
  set: (v: any) => void;
  hours: HoursRow[];
  setHours: (v: HoursRow[]) => void;
}) {
  return (
    <div className="space-y-4">
      <h2 className="text-lg font-extrabold text-navy-900">SEO &amp; discovery</h2>
      <Field label="Keywords (comma-separated)" htmlFor="keywords">
        <Input
          id="keywords"
          maxLength={500}
          value={form.keywords}
          onChange={(e) => set({ ...form, keywords: e.target.value })}
          placeholder="restaurant, jollof rice, family dining, Enugu"
        />
      </Field>
      <Field label="Meta description (max 200 characters)" htmlFor="metaDescription">
        <Textarea
          id="metaDescription"
          rows={2}
          maxLength={200}
          value={form.metaDescription}
          onChange={(e) => set({ ...form, metaDescription: e.target.value })}
          placeholder="Shown in Google search results"
        />
      </Field>

      <div>
        <p className="mb-2 text-sm font-bold text-navy-900">Operating hours</p>
        <div className="space-y-1.5 rounded-lg border border-line p-3">
          {hours.map((h) => (
            <div key={h.weekday} className="grid grid-cols-[100px_1fr_auto] items-center gap-2">
              <span className="text-xs font-semibold text-navy-700">{DAYS[h.weekday]}</span>
              {h.isClosed ? (
                <span className="text-xs text-navy-600">Closed</span>
              ) : (
                <div className="flex items-center gap-2">
                  <Input
                    type="time"
                    value={h.opensAt}
                    onChange={(e) => {
                      const next = [...hours];
                      next[h.weekday] = { ...h, opensAt: e.target.value };
                      setHours(next);
                    }}
                    className="h-9"
                  />
                  <span className="text-xs text-navy-600">to</span>
                  <Input
                    type="time"
                    value={h.closesAt}
                    onChange={(e) => {
                      const next = [...hours];
                      next[h.weekday] = { ...h, closesAt: e.target.value };
                      setHours(next);
                    }}
                    className="h-9"
                  />
                </div>
              )}
              <label className="flex items-center gap-1 text-xs text-navy-600">
                <input
                  type="checkbox"
                  checked={h.isClosed}
                  onChange={(e) => {
                    const next = [...hours];
                    next[h.weekday] = { ...h, isClosed: e.target.checked };
                    setHours(next);
                  }}
                />
                Closed
              </label>
            </div>
          ))}
        </div>
      </div>

      <div className="grid gap-3 md:grid-cols-2">
        {[
          { k: "facebook", label: "Facebook URL (optional)" },
          { k: "instagram", label: "Instagram URL (optional)" },
          { k: "twitter", label: "X / Twitter URL (optional)" },
          { k: "linkedin", label: "LinkedIn URL (optional)" },
          { k: "whatsapp", label: "WhatsApp URL (optional)" },
        ].map((s) => (
          <Field key={s.k} label={s.label} htmlFor={s.k}>
            <Input
              id={s.k}
              type="url"
              value={form[s.k]}
              onChange={(e) => set({ ...form, [s.k]: e.target.value })}
              onBlur={(e) =>
                set({
                  ...form,
                  [s.k]: s.k === "whatsapp" ? normalizeWhatsAppUrl(e.target.value) : normalizeUrl(e.target.value),
                })
              }
              placeholder={s.k === "whatsapp" ? "https://wa.me/2348012345678 or +2348012345678" : "https://"}
            />
          </Field>
        ))}
      </div>
    </div>
  );
}