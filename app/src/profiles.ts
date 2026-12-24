// The three PC profiles.
import type { Plan, PlanProfile, ProfileKey } from "./types";

export const PROFILE_ORDER: ProfileKey[] = ["Low", "Balanced", "High"];

export function profileInfo(plan: Plan | null, key: ProfileKey): PlanProfile {
  const found = plan?.Profiles?.find((p) => p.Key === key);
  if (found) return found;
  const names: Record<ProfileKey, string> = { Low: "LOW-END", Balanced: "MID-END", High: "HIGH-END" };
  const powers: Record<ProfileKey, string> = { Low: "Raspberry X Low", Balanced: "Raspberry X Balanced", High: "Raspberry X Ultimate" };
  return { Key: key, DisplayName: names[key], IntendedFor: "", PowerPlan: powers[key], Recommended: plan?.RecommendedProfile === key };
}

export function profileShort(key: ProfileKey): string {
  if (key === "Low") return "Low-end";
  if (key === "High") return "High-end";
  return "Balanced";
}

export function profileBullets(key: ProfileKey): string[] {
  if (key === "Low") return ["For older PCs and hard drives", "Cooler and quieter power plan", "Less background work on slow drives"];
  if (key === "Balanced") return ["For most laptops and desktops", "Fast when plugged in", "Rests when there is nothing to do"];
  return ["For strong gaming PCs", "Processor always at full speed", "Graphics card manages its own memory"];
}

/** What is different in this profile. The values are the ones in Profile.psd1 and RaspberryX-Plans.psd1. */
export const PROFILE_DETAILS: Record<ProfileKey, { who: string; only: { title: string; text: string }[] }> = {
  Low: {
    who: "PCs with less than 8 GB of memory, fewer than 4 processor threads, or Windows on a hard drive.",
    only: [
      { title: "Raspberry X Low power plan", text: "The processor rests at 5% and speeds up when there is work. That keeps weak coolers quiet. It is never slowed down on purpose." },
      { title: "SysMain off on hard drives", text: "SysMain loads apps into memory before you open them. On a slow drive this work makes the PC lag, so it is turned off there." },
      { title: "Hardware GPU scheduling off", text: "Older graphics cards run more smoothly when Windows plans their work." },
    ],
  },
  Balanced: {
    who: "Most PCs and laptops: 8 GB of memory or more and Windows on an SSD.",
    only: [
      { title: "Raspberry X Balanced power plan", text: "Prefers speed when plugged in and speeds up at once when there is work. The processor rests at 10% while the PC is idle, which saves power and heat." },
      { title: "Hardware GPU scheduling off", text: "The safest choice for mid-range graphics cards. You can turn it on under System, Gaming." },
    ],
  },
  High: {
    who: "Gaming PCs with 16 GB of memory or more, 8 processor threads or more, and Windows on an SSD.",
    only: [
      { title: "Raspberry X Ultimate power plan", text: "Keeps the processor at 100% and all its cores awake while plugged in, so games never wait for it to speed up. The PC uses more power and gets warmer." },
      { title: "Hardware GPU scheduling on", text: "The graphics card manages its own memory. This can lower the delay in games and is needed for DLSS frame generation." },
    ],
  },
};
