"use client";

import { useState } from "react";
import { logInviteShared } from "./actions";

export function InviteCard({
  squadId,
  code,
  inviterId,
  src,
}: {
  squadId: string;
  code: string;
  inviterId: string;
  src: string | null;
}) {
  const [copied, setCopied] = useState(false);

  // ref = who invited; src = the inviter's group (e.g. "class"), so friends
  // of classmates are counted with the class.
  function inviteUrl() {
    const params = new URLSearchParams({ ref: inviterId });
    if (src) params.set("src", src);
    return `${window.location.origin}/join/${code}?${params}`;
  }

  async function share() {
    const url = inviteUrl();
    void logInviteShared(squadId);

    // Share the link only: with a title or text attached, some apps receive
    // a small text file instead of a tappable link.
    if (navigator.share) {
      try {
        await navigator.share({ url });
        return;
      } catch (e) {
        if (e instanceof DOMException && e.name === "AbortError") return;
        // Share sheet unavailable; fall back to copying.
      }
    }
    await copyLink(url);
  }

  async function copyLink(url: string) {
    await navigator.clipboard.writeText(url);
    setCopied(true);
    setTimeout(() => setCopied(false), 2000);
  }

  return (
    <div className="flex w-full items-center gap-3 rounded-3xl bg-lime px-5 py-4">
      <button onClick={share} className="flex flex-1 items-center gap-3 text-left">
        <span className="text-2xl">🔗</span>
        <span className="flex-1">
          <span className="block font-bold">Invite friends</span>
          <span className="block text-xs text-foreground">
            Anyone with the link can join this squad.
          </span>
        </span>
      </button>
      <button
        onClick={() => {
          void logInviteShared(squadId);
          void copyLink(inviteUrl());
        }}
        className="rounded-full bg-foreground px-3 py-1.5 text-xs font-bold text-white"
      >
        {copied ? "Copied!" : "Copy link"}
      </button>
    </div>
  );
}
