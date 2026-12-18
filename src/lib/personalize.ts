"use client";
const SEEN_KEY = "os_seen_v1", SEED_KEY = "os_seed_v1", VISIT_KEY = "os_visit_v1";
export function getSeen(): Set<string> { try { return new Set<string>(JSON.parse(localStorage.getItem(SEEN_KEY) || "[]")); } catch { return new Set(); } }
export function markSeen(slugs: string[]) { try { const s = getSeen(); slugs.forEach((x) => s.add(x)); localStorage.setItem(SEEN_KEY, JSON.stringify([...s].slice(-500))); } catch {} }
export function visitSeed(): number { try { const now = Date.now(); const last = +(localStorage.getItem(VISIT_KEY) || 0); let seed = +(localStorage.getItem(SEED_KEY) || 0); if (!seed || now - last > 30 * 60 * 1000) { seed = Math.floor(Math.random() * 2147483647); localStorage.setItem(SEED_KEY, String(seed)); } localStorage.setItem(VISIT_KEY, String(now)); return seed; } catch { return 1; } }
export function hashStr(s: string): number { let h = 2166136261; for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619); } return h >>> 0; }
export function orderKey(slug: string, seed: number): number { return hashStr(slug + ":" + seed); }
