import { createAdminClient } from "@/lib/supabase/admin";
import { decrypt } from "@/lib/encryption";
import crypto from "node:crypto";

export interface FlutterwaveConfig { publicKey: string; secretKey: string; webhookSecret: string }
export async function getFlutterwaveConfig(countryCode: string): Promise<FlutterwaveConfig | null> {
  const envPublicKey = process.env.FLUTTERWAVE_PUBLIC_KEY;
  const envSecretKey = process.env.FLUTTERWAVE_SECRET_KEY;
  const envWebhookSecret = process.env.FLUTTERWAVE_WEBHOOK_SECRET;
  if (envPublicKey && envSecretKey && envWebhookSecret) return { publicKey: envPublicKey, secretKey: envSecretKey, webhookSecret: envWebhookSecret };
  const admin = createAdminClient();
  const { data: gateway, error: gatewayError } = await admin.from("payment_gateways").select("id")
    .eq("provider", "flutterwave").eq("country_code", countryCode).eq("is_enabled", true).maybeSingle();
  if (gatewayError || !gateway) return null;
  const { data: credentials, error } = await admin.from("payment_credentials").select("credential_type,encrypted_value").eq("gateway_id", gateway.id);
  if (error || !credentials) return null;
  const config: Partial<FlutterwaveConfig> = {};
  for (const credential of credentials) {
    const value = decrypt(credential.encrypted_value);
    if (credential.credential_type === "public_key") config.publicKey = value;
    if (credential.credential_type === "secret_key") config.secretKey = value;
    if (credential.credential_type === "webhook_secret") config.webhookSecret = value;
  }
  return config.publicKey && config.secretKey && config.webhookSecret ? config as FlutterwaveConfig : null;
}

export async function initializeFlutterwavePayment(config: FlutterwaveConfig, amount: number, currency: string, email: string, txRef: string): Promise<{ link: string }> {
  const configuredUrl = process.env.NEXT_PUBLIC_SITE_URL || process.env.NEXT_PUBLIC_APP_URL || (process.env.VERCEL_URL ? `https://${process.env.VERCEL_URL}` : "");
  const siteUrl = configuredUrl.replace(/\/$/, "");
  if (!/^https:\/\//i.test(siteUrl)) throw new Error("Set NEXT_PUBLIC_SITE_URL to the deployed HTTPS application URL.");
  const response = await fetch("https://api.flutterwave.com/v3/payments", {
    method: "POST", headers: { Authorization: `Bearer ${config.secretKey}`, "Content-Type": "application/json" },
    body: JSON.stringify({ tx_ref: txRef, amount, currency, redirect_url: `${siteUrl}/payments/callback`, customer: { email },
      customizations: { title: "OrizzonSearch", description: "Business plan payment" }, meta: { purpose: "business_plan" } }),
    cache: "no-store",
  });
  const data = await response.json().catch(() => ({}));
  if (!response.ok || !data?.data?.link) throw new Error(data?.message || `Flutterwave checkout initialization failed (${response.status}).`);
  return { link: data.data.link };
}

export async function verifyFlutterwavePayment(config: FlutterwaveConfig, transactionId: string, expected?: { txRef: string; amount: number; currency: string }): Promise<boolean> {
  if (!/^\d+$/.test(transactionId)) return false;
  const response = await fetch(`https://api.flutterwave.com/v3/transactions/${transactionId}/verify`, {
    headers: { Authorization: `Bearer ${config.secretKey}` }, cache: "no-store",
  });
  if (!response.ok) return false;
  const result = await response.json();
  const payment = result?.data;
  if (result?.status !== "success" || payment?.status !== "successful") return false;
  if (expected && (payment.tx_ref !== expected.txRef || String(payment.currency).toUpperCase() !== expected.currency.toUpperCase() || Math.abs(Number(payment.amount) - expected.amount) > 0.009)) return false;
  return true;
}

export function verifyFlutterwaveWebhook(config: FlutterwaveConfig, _payload: string, signature: string): boolean {
  if (!config.webhookSecret || !signature) return false;
  const expected = Buffer.from(config.webhookSecret, "utf8");
  const received = Buffer.from(signature, "utf8");
  return expected.length === received.length && crypto.timingSafeEqual(expected, received);
}