import { PhGithubLogo, PhGoogleLogo } from "@phosphor-icons/vue";
import type { Component } from "vue";

// How a provider reads on the sign-in page and in the profile; which ones
// exist and are on is the server's (GET /auth/providers).
const LOOKS: Record<string, { name: string; icon: Component }> = {
  google: { name: "Google", icon: PhGoogleLogo },
  github: { name: "GitHub", icon: PhGithubLogo },
};

export const providerLook = (key: string) => LOOKS[key] ?? { name: key, icon: PhGoogleLogo };
