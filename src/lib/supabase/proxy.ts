import { createServerClient } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";
import {
  ATTRIBUTION_MAX_AGE,
  REF_COOKIE,
  SRC_COOKIE,
  VISITOR_COOKIE,
  cleanSrc,
  cleanUuid,
} from "@/lib/attribution";

// Link-preview fetchers (iMessage, WhatsApp, Slack, …) aren't people.
const BOT_UA = /bot|crawler|spider|facebookexternalhit|preview|whatsapp|slack|discord|telegram|embedly/i;

// Refreshes the Supabase auth session on every request so it never expires
// mid-visit, and writes the refreshed cookies onto the response.
export async function updateSession(request: NextRequest) {
  let response = NextResponse.next({ request });

  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
  // Before Supabase is configured, let the app run without auth.
  if (!url || !key) return response;

  const supabase = createServerClient(url, key, {
    cookies: {
      getAll() {
        return request.cookies.getAll();
      },
      setAll(cookiesToSet, headers) {
        cookiesToSet.forEach(({ name, value }) =>
          request.cookies.set(name, value),
        );
        response = NextResponse.next({ request });
        cookiesToSet.forEach(({ name, value, options }) =>
          response.cookies.set(name, value, options),
        );
        Object.entries(headers).forEach(([k, v]) => response.headers.set(k, v));
      },
    },
  });

  // Must run before anything else so a token refresh lands on this response.
  await supabase.auth.getClaims();

  await trackVisit(request, response, supabase);

  return response;
}

// Pilot tracking: remember ?src= and ?ref= from the link someone arrived on,
// give each browser an anonymous id, and log real opens of an invite link.
async function trackVisit(
  request: NextRequest,
  response: NextResponse,
  supabase: ReturnType<typeof createServerClient>,
) {
  // Only full page loads, not prefetches or in-app navigations.
  const isPageLoad =
    request.method === "GET" &&
    !request.headers.has("rsc") &&
    !request.headers.has("next-router-prefetch") &&
    !BOT_UA.test(request.headers.get("user-agent") ?? "");
  if (!isPageLoad) return;

  const cookie = { maxAge: ATTRIBUTION_MAX_AGE, path: "/", sameSite: "lax" as const, httpOnly: true };
  const params = request.nextUrl.searchParams;

  let vid = cleanUuid(request.cookies.get(VISITOR_COOKIE)?.value);
  if (!vid) {
    vid = crypto.randomUUID();
    response.cookies.set(VISITOR_COOKIE, vid, cookie);
  }
  const src = cleanSrc(params.get("src"));
  if (src) response.cookies.set(SRC_COOKIE, src, cookie);
  const ref = cleanUuid(params.get("ref"));
  if (ref) response.cookies.set(REF_COOKIE, ref, cookie);

  const invite = request.nextUrl.pathname.match(/^\/join\/([^/]+)\/?$/);
  if (invite) {
    // Tracking must never break the page, so errors are ignored.
    await supabase.rpc("log_invite_opened", {
      p_code: decodeURIComponent(invite[1]),
      p_visitor: vid,
      p_src: src ?? cleanSrc(request.cookies.get(SRC_COOKIE)?.value),
      p_ref: ref ?? cleanUuid(request.cookies.get(REF_COOKIE)?.value),
    });
  }
}
