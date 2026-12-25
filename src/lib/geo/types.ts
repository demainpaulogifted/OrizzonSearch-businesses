export type LocationAccuracy = "rooftop" | "building" | "street" | "locality" | "approximate";

export type AddressSuggestion = {
  placeId: string;            // e.g. "osm:W704991085" - keep separate from your own IDs
  source: "osm";
  label: string;              // full human-readable address
  name: string | null;
  addressLine1: string | null;
  district: string | null;
  city: string | null;
  stateRegion: string | null;
  countryCode: string | null; // ISO 3166-1 alpha-2
  postalCode: string | null;
  lat: number;
  lng: number;
  accuracy: LocationAccuracy;
};