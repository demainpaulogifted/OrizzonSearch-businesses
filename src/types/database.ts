export const APP_ROLES = [
  "customer",
  "business_owner",
  "super_admin",
  "finance_admin",
  "business_moderator",
  "event_moderator",
  "support_admin",
  "content_admin",
] as const;
export type AppRole = (typeof APP_ROLES)[number];

export const ADMIN_ROLES: AppRole[] = [
  "super_admin",
  "finance_admin",
  "business_moderator",
  "event_moderator",
  "support_admin",
  "content_admin",
];

export type SubmissionStatus = "draft" | "payment_pending" | "submitted" | "completed";
export type ModerationStatus = "pending_review" | "approved" | "rejected" | "suspended";
export type VerificationStatus = "unverified" | "pending" | "verified";
export type PublicationStatus = "unpublished" | "published";

export interface Profile {
  id: string;
  email: string | null;
  full_name: string | null;
  avatar_url: string | null;
  phone: string | null;
  created_at: string;
  updated_at: string;
}

export interface BusinessCategory {
  id: string;
  name: string;
  slug: string;
  icon: string | null;
  image_url: string | null;
  sort_order: number;
  is_active: boolean;
}

export interface Country {
  code: string;
  name: string;
  currency_code: string;
  phone_code: string | null;
  business_plans_enabled: boolean;
  events_enabled: boolean;
  event_promotion_enabled: boolean;
  advertising_enabled: boolean;
  is_active: boolean;
}

export interface Currency {
  code: string;
  name: string;
  symbol: string;
  decimals: number;
}

export interface Business {
  id: string;
  owner_id: string;
  name: string;
  slug: string;
  description: string | null;
  category_id: string | null;
  logo_url: string | null;
  website: string | null;
  primary_phone: string | null;
  submission_status: SubmissionStatus;
  moderation_status: ModerationStatus;
  verification_status: VerificationStatus;
  publication_status: PublicationStatus;
  created_at: string;
  updated_at: string;
}

export interface BusinessLocation {
  id: string;
  business_id: string;
  name: string;
  slug: string;
  address_line1: string | null;
  address_line2: string | null;
  country_code: string | null;
  state_region: string | null;
  city: string | null;
  postal_code: string | null;
  latitude: number | null;
  longitude: number | null;
  is_primary: boolean;
  moderation_status: ModerationStatus;
  verification_status: VerificationStatus;
  publication_status: PublicationStatus;
  created_at: string;
  updated_at: string;
}