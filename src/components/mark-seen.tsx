"use client";
import { useEffect } from "react";
import { markSeen } from "@/lib/personalize";
export function MarkSeen({ slug }: { slug: string }) { useEffect(() => { markSeen([slug]); }, [slug]); return null; }
