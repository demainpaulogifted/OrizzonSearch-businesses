"use client";

import { useEffect, useState, useTransition } from "react";
import { useFormStatus } from "react-dom";
import { CheckCircle2, CreditCard, MapPin, Search, Sparkles } from "lucide-react";
import { Button, Card, Field, Input, Select, Spinner, Textarea } from "@/components/ui";
import { useToast } from "@/components/toast";
import { checkSlugAvailability, submitBusiness, saveDraft, getListingFee } from "@/lib/business/actions";
import type { ActionState } from "@/lib/validation";
import { isValidSlug, slugify } from "@/lib/slug";
import { cn } from "@/lib/utils";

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
  const [saving, startSaving] = useTransition();
  const [paying, startPaying] = useTransition();
  const [slugState, setSlugState] = useState<{ available: boolean | null; suggested?: string }>({ available: null });
  const [logo, setLogo] = useState<{ file: File; dataUrl: string } | null>(null);
  const [fee, setFee] = useState<{ amount: number; currency: string } | null>(null);
  const [feeError, setFeeError] = useState<string | null>(null);
  const [feeLoading, setFeeLoading] = useState(false);
  const { push } = useToast();

  const [form, setForm] = useState(() => ({
    step1: {
      name: initialPayload?.step1?.name ?? "",
      categoryId: initialPayload?.step1?.categoryId ?? categories[0]?.id ?? "",
      phone: initialPayload?.step1?.phone ?? "",
      website: initialPayload?.step1?.website ?? "",
      description: initialPayload?.step1?.description ?? "",
      tagline: initialPayload?.step1?.tagline ?? "",
      slug: initialPayload?.step1?.slug ?? "",
    },
    step2: {
      locationName: initialPayload?.step2?.locationName ?? "",
      countryCode: initialPayload?.step2?.countryCode ?? "NG",
      stateRegion: initialPayload?.step2?.stateRegion ?? "",
      city: initialPayload?.step2?.city ?? "",
      addressLine1: initialPayload?.step2?.addressLine1 ?? "",
      postalCode: initialPayload?.step2?.postalCode ?? "",
      latitude: initialPayload?.step2?.latitude ?? "",
      longitude: initialPayload?.step2?.longitude ?? "",
    },
    step3: {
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

  // Auto-slug from name
  useEffect(() => {
    if (form.step1.name && !form.step1.slug) {
      setForm((f) => ({ ...f, step1: { ...f.step1, slug: slugify(f.step1.name) } }));
    }
  }, [form.step1.name, form.step1.slug]);

  // Debounced slug availability
  useEffect(() => {
    const s = form.step1.slug;
    if (!isValidSlug(s)) {
      setSlugState({ available: null });
      return;
    }
    setSlugState({ available: null });
    const t = setTimeout(async () => {
      const r = await checkSlugAvailability(s);
      setSlugState({ available: r.available, suggested: r.suggested });
    }, 400);
    return () => clearTimeout(t);
  }, [form.step1.slug]);

  // Auto-save draft
  useEffect(() => {
    const t = setTimeout(() => {
      startSaving(async () => {
        const fd = new FormData();
        fd.set("draftId", draftId);
        fd.set(
          "payload",
          JSON.stringify({
            ...form,
            logoFile: logo
              ? { dataUrl: logo.dataUrl, name: logo.file.name, type: logo.file.type }
              : undefined,
          })
        );
        const r = await saveDraft({ ok: false, message: null, error: null }, fd);
        if (r.ok) push("Draft saved", "success");
      });
    }, 1500);
    return () => clearTimeout(t);
  }, [form, logo, draftId, push]);

  // Load listing fee when entering step 4 (or when country changes)
  useEffect(() => {
    if (step !== 4) return;
    let cancelled = false;
    (async () => {
      setFeeLoading(true);
      setFeeError(null);
      setFee(null);
      const r = await getListingFee(form.step2.countryCode || "NG");
      if (cancelled) return;
      setFeeLoading(false);
      if (!r.ok || r.amount == null || !r.currency) {
        setFeeError(r.error || "Could not load listing fee.");
        return;
      }
      setFee({ amount: r.amount, currency: r.currency });
    })();
    return () => {
      cancelled = true;
    };
  }, [step, form.step2.countryCode]);

  function set<K extends keyof typeof form>(k: K, v: (typeof form)[K]) {
    setForm((f) => ({ ...f, [k]: v }));
  }

  async function onPay() {
    setState({ ok: false, message: null, error: null });
    startPaying(async () => {
      const fd = new FormData();
      fd.set("draftId", draftId);
      fd.set(
        "payload",
        JSON.stringify({
          ...form,
          logoFile: logo
            ? { dataUrl: logo.dataUrl, name: logo.file.name, type: logo.file.type }
            : undefined,
        })
      );
      const r = await submitBusiness({ ok: false, message: null, error: null }, fd);
      setState(r);
      const paymentUrl = (r as typeof r & { paymentUrl?: string }).paymentUrl;
      if (r.ok && paymentUrl) {
        window.location.assign(paymentUrl);
        return;
      }
      if (r.error) push(r.error, "error");
      if (r.message && r.ok) push(r.message, "success");
    });
  }

  const nextDisabled =
    step === 1
      ? !form.step1.name || !form.step1.slug || slugState.available === false
      : step === 2
        ? !form.step2.locationName || !form.step2.city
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
            logo={logo}
            onLogoChange={setLogo}
            slugState={slugState}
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
          <p className="text-xs text-navy-600">
            <span className="hidden md:inline">Draft auto-saves every 1.5s. </span>
            Your progress is preserved if you close this page.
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
}: {
  businessName: string;
  countryCode: string;
  city: string;
  fee: { amount: number; currency: string } | null;
  feeError: string | null;
  feeLoading: boolean;
  paying: boolean;
  onPay: () => void;
}) {
  return (
    <div className="space-y-4">
      <h2 className="text-lg font-extrabold text-navy-900">Confirm & pay listing fee</h2>
      <p className="text-sm text-navy-700">
        You are about to list <strong>{businessName || "your business"}</strong>
        {city ? (
          <>
            {" "}
            in <strong>{city}</strong>
          </>
        ) : null}
        . This is a <strong>one-time listing fee</strong> set by the administrator for your location
        ({countryCode}). Paying this fee submits your business for review. It is not a subscription.
      </p>

      <div className="rounded-xl border border-line bg-soft p-4">
        {feeLoading && (
          <div className="flex items-center gap-2 text-sm text-navy-700">
            <Spinner /> Loading listing fee…
          </div>
        )}
        {!feeLoading && feeError && (
          <p className="text-sm text-red-700" role="alert">
            {feeError}
          </p>
        )}
        {!feeLoading && fee && (
          <div className="space-y-1">
            <p className="text-xs font-semibold uppercase tracking-wide text-navy-600">
              Amount to pay
            </p>
            <p className="text-3xl font-extrabold text-navy-900">
              {formatMoney(fee.amount, fee.currency)}
            </p>
            <p className="text-xs text-navy-600">
              You will be redirected to Flutterwave to complete payment securely. After a successful
              payment you will be brought back and your business will be marked as submitted for review.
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
            <Spinner /> Redirecting to payment…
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
  logo,
  onLogoChange,
  slugState,
}: {
  form: any;
  set: (v: any) => void;
  categories: Category[];
  logo: { file: File; dataUrl: string } | null;
  onLogoChange: (v: { file: File; dataUrl: string } | null) => void;
  slugState: { available: boolean | null; suggested?: string };
}) {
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
            onChange={(e) => set({ ...form, categoryId: e.target.value })}
          >
            {categories.map((c) => (
              <option key={c.id} value={c.id}>
                {c.name}
              </option>
            ))}
          </Select>
        </Field>
        <Field label="Primary phone" htmlFor="phone">
          <Input
            id="phone"
            type="tel"
            maxLength={30}
            value={form.phone}
            onChange={(e) => set({ ...form, phone: e.target.value })}
          />
        </Field>
        <Field label="Website (optional)" htmlFor="website">
          <Input
            id="website"
            type="url"
            value={form.website}
            onChange={(e) => set({ ...form, website: e.target.value })}
            placeholder="https://"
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

      <Field label="Description" htmlFor="description">
        <Textarea
          id="description"
          rows={4}
          maxLength={2000}
          value={form.description}
          onChange={(e) => set({ ...form, description: e.target.value })}
        />
      </Field>

      <div className="grid gap-4 md:grid-cols-[160px_1fr]">
        <div>
          <p className="mb-1.5 text-sm font-medium text-navy-900">Logo</p>
          <label
            className={cn(
              "grid aspect-square cursor-pointer place-items-center overflow-hidden rounded-lg border-2 border-dashed border-line bg-soft text-xs text-navy-600 hover:border-primary-600"
            )}
          >
            {logo ? (
              <img src={logo.dataUrl} alt="logo preview" className="h-full w-full object-cover" />
            ) : (
              <span className="px-2 text-center">Click to upload (PNG/JPG)</span>
            )}
            <input
              type="file"
              accept="image/*"
              hidden
              onChange={(e) => {
                const f = e.target.files?.[0];
                if (!f) return;
                const r = new FileReader();
                r.onload = () => onLogoChange({ file: f, dataUrl: r.result as string });
                r.readAsDataURL(f);
              }}
            />
          </label>
        </div>
        <div>
          <Field label="Public URL preview" htmlFor="slug">
            <div className="flex items-center rounded-lg border border-line bg-white px-3 text-sm">
              <span className="shrink-0 text-navy-600">orizzonsearch.com/biz/</span>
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
        </div>
      </div>
    </div>
  );
}

function Step2({
  form,
  set,
  businessName,
}: {
  form: any;
  set: (v: any) => void;
  businessName: string;
}) {
  function pickFromMap() {
    if (!navigator.geolocation) return;
    navigator.geolocation.getCurrentPosition(
      (pos) =>
        set({
          ...form,
          latitude: String(pos.coords.latitude.toFixed(6)),
          longitude: String(pos.coords.longitude.toFixed(6)),
        }),
      () =>
        alert(
          "Could not access location. Please enter coordinates or choose a city manually."
        ),
      { enableHighAccuracy: true, timeout: 10000 }
    );
  }

  return (
    <div className="space-y-4">
      <h2 className="text-lg font-extrabold text-navy-900">Location</h2>
      <Field label="Location name" htmlFor="locationName">
        <Input
          id="locationName"
          required
          maxLength={120}
          value={form.locationName}
          onChange={(e) => set({ ...form, locationName: e.target.value })}
          placeholder={
            businessName ? `e.g. ${businessName} - Lagos branch` : "e.g. Main branch"
          }
        />
      </Field>
      <div className="grid gap-4 md:grid-cols-3">
        <Field label="Country" htmlFor="countryCode">
          <Select
            id="countryCode"
            value={form.countryCode}
            onChange={(e) => set({ ...form, countryCode: e.target.value })}
          >
            <option value="NG">Nigeria</option>
            <option value="GH">Ghana</option>
            <option value="GB">United Kingdom</option>
            <option value="US">United States</option>
            <option value="CM">Cameroon</option>
            <option value="CI">Cote d&apos;Ivoire</option>
            <option value="SN">Senegal</option>
            <option value="ZA">South Africa</option>
            <option value="MW">Malawi</option>
            <option value="KE">Kenya</option>
            <option value="UG">Uganda</option>
            <option value="RW">Rwanda</option>
            <option value="TZ">Tanzania</option>
            <option value="EG">Egypt</option>
          </Select>
        </Field>
        <Field label="State / region" htmlFor="stateRegion">
          <Input
            id="stateRegion"
            maxLength={80}
            value={form.stateRegion}
            onChange={(e) => set({ ...form, stateRegion: e.target.value })}
          />
        </Field>
        <Field label="City" htmlFor="city">
          <Input
            id="city"
            required
            maxLength={80}
            value={form.city}
            onChange={(e) => set({ ...form, city: e.target.value })}
          />
        </Field>
      </div>
      <Field label="Street address" htmlFor="addressLine1">
        <Input
          id="addressLine1"
          maxLength={200}
          value={form.addressLine1}
          onChange={(e) => set({ ...form, addressLine1: e.target.value })}
        />
      </Field>
      <div className="grid gap-4 md:grid-cols-3">
        <Field label="Postal code" htmlFor="postalCode">
          <Input
            id="postalCode"
            maxLength={20}
            value={form.postalCode}
            onChange={(e) => set({ ...form, postalCode: e.target.value })}
          />
        </Field>
        <Field label="Latitude" htmlFor="latitude">
          <Input
            id="latitude"
            type="number"
            step="any"
            value={form.latitude}
            onChange={(e) => set({ ...form, latitude: e.target.value })}
            placeholder="-90 to 90"
          />
        </Field>
        <Field label="Longitude" htmlFor="longitude">
          <Input
            id="longitude"
            type="number"
            step="any"
            value={form.longitude}
            onChange={(e) => set({ ...form, longitude: e.target.value })}
            placeholder="-180 to 180"
          />
        </Field>
      </div>
      <Button type="button" variant="outline" onClick={pickFromMap}>
        <MapPin className="size-4" /> Use my current location
      </Button>
      <p className="rounded-lg bg-soft p-3 text-xs text-navy-600">
        Coordinates are used for the map pin, directions and nearby-search features. Physical
        location verification happens as part of the Verified subscription in Phase 3.
      </p>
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
              placeholder="https://"
            />
          </Field>
        ))}
      </div>
    </div>
  );
}
