import { cookies } from "next/headers";
import type { createClient } from "@/lib/supabase/server";

// Pilot tracking. The proxy (src/lib/supabase/proxy.ts) stores these from
// links like /join/abc?src=class&ref=<inviter id>; after sign-in they're
// copied onto the profile by claim_attribution (0006_tracking.sql).
export const VISITOR_COOKIE = "ss_vid";
export const SRC_COOKIE = "ss_src";
export const REF_COOKIE = "ss_ref";
export const ATTRIBUTION_MAX_AGE = 60 * 60 * 24 * 90; // 90 days

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function cleanSrc(value: string | null | undefined) {
  const v = value?.trim().toLowerCase();
  return v && /^[a-z0-9_-]{1,32}$/.test(v) ? v : null;
}

export function cleanUuid(value: string | null | undefined) {
  return value && UUID.test(value) ? value.toLowerCase() : null;
}

type Attribution = { vid: string | null; src: string | null; ref: string | null };

export async function readAttribution(): Promise<Attribution> {
  const jar = await cookies();
  return {
    vid: cleanUuid(jar.get(VISITOR_COOKIE)?.value),
    src: cleanSrc(jar.get(SRC_COOKIE)?.value),
    ref: cleanUuid(jar.get(REF_COOKIE)?.value),
  };
}

// Run right after sign-in. `fromUrl` wins over cookies, for magic links
// opened in a different browser than the one that asked for them.
export async function claimAttribution(
  supabase: Awaited<ReturnType<typeof createClient>>,
  fromUrl: Partial<Attribution> = {},
) {
  const saved = await readAttribution();
  // Tracking must never block sign-in, so errors are ignored.
  await supabase.rpc("claim_attribution", {
    p_visitor: fromUrl.vid ?? saved.vid,
    p_src: fromUrl.src ?? saved.src,
    p_ref: fromUrl.ref ?? saved.ref,
  });
}
