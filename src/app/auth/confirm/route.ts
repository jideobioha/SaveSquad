import { NextResponse, type NextRequest } from "next/server";
import { claimAttribution, cleanSrc, cleanUuid } from "@/lib/attribution";
import { createClient } from "@/lib/supabase/server";

// The magic link lands here with a one-time code; swap it for a session.
export async function GET(request: NextRequest) {
  const { searchParams, origin } = request.nextUrl;
  const code = searchParams.get("code");
  const nextParam = searchParams.get("next") ?? "/";
  const next =
    nextParam.startsWith("/") && !nextParam.startsWith("//") ? nextParam : "/";

  if (code) {
    const supabase = await createClient();
    const { error } = await supabase.auth.exchangeCodeForSession(code);
    if (!error) {
      await claimAttribution(supabase, {
        vid: cleanUuid(searchParams.get("vid")) ?? undefined,
        src: cleanSrc(searchParams.get("src")) ?? undefined,
        ref: cleanUuid(searchParams.get("ref")) ?? undefined,
      });
      return NextResponse.redirect(`${origin}${next}`);
    }
  }

  return NextResponse.redirect(`${origin}/auth/error`);
}
