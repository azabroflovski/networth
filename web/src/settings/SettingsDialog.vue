<script setup lang="ts">
import {
  PhCaretLeft,
  PhClockCounterClockwise,
  PhCurrencyCircleDollar,
  PhDevices,
  PhFolders,
  PhGear,
  PhPaintBrush,
  PhTag,
  PhUserCircle,
  PhUsers,
  PhX,
} from "@phosphor-icons/vue";
import {
  DialogClose,
  DialogContent,
  DialogOverlay,
  DialogPortal,
  DialogRoot,
  DialogTitle,
} from "reka-ui";
import { type Component, computed, ref } from "vue";
import { type LocationQueryRaw, RouterLink, useRoute, useRouter } from "vue-router";
import { t } from "@/lib/i18n";
import UiButton from "@/ui/UiButton.vue";
import { session, workspace } from "@/app/session";
import ActivitySettings from "./ActivitySettings.vue";
import CategorySettings from "./CategorySettings.vue";
import MemberSettings from "./MemberSettings.vue";
import AppearanceSettings from "./AppearanceSettings.vue";
import ProfileSettings from "./ProfileSettings.vue";
import RateSettings from "./RateSettings.vue";
import SessionsSettings from "./SessionsSettings.vue";
import TagSettings from "./TagSettings.vue";
import WorkspaceSettings from "./WorkspaceSettings.vue";
import { ACCOUNT_SECTIONS, SECTION_PARAMS, type Section, WORKSPACE_SECTIONS } from "./sections";

// Settings open over the page they were called from, as in Notion: the
// person's own (profile) and the workspace's, in one window. The section is
// in the address (?settings=tags), so a link opens it and Back closes it.
const sections: Record<Section, Component> = {
  profile: ProfileSettings,
  appearance: AppearanceSettings,
  sessions: SessionsSettings,
  workspace: WorkspaceSettings,
  rates: RateSettings,
  categories: CategorySettings,
  tags: TagSettings,
  members: MemberSettings,
  activity: ActivitySettings,
};

const icons = {
  profile: PhUserCircle,
  appearance: PhPaintBrush,
  sessions: PhDevices,
  workspace: PhGear,
  rates: PhCurrencyCircleDollar,
  categories: PhFolders,
  tags: PhTag,
  members: PhUsers,
  activity: PhClockCounterClockwise,
} as const;

const version = import.meta.env.APP_VERSION;
const route = useRoute();
const router = useRouter();

const current = computed<Section | null>(() => {
  const value = route.query.settings;
  return typeof value === "string" && value in sections ? (value as Section) : null;
});

const open = computed({
  get: () => current.value !== null,
  set: (value: boolean) => {
    if (value) return;
    // Opened from a page of the app: step back to it, so Back does not
    // reopen the window. Opened by a link: just drop the parameter.
    if (window.history.state?.back) {
      router.back();
      return;
    }
    const { settings: _, ...query } = route.query;
    router.replace({ query });
  },
});

// Narrow, the window shows the list of sections or one section, with a way
// back to the list.
const listing = ref(false);
// A section's own place in it is left with it.
const go = (section: Section) => {
  listing.value = false;
  const query: LocationQueryRaw = { ...route.query, settings: section };
  for (const key of Object.values(SECTION_PARAMS).flat()) delete query[key];
  router.replace({ query });
};

const groups = computed(() => [
  { title: t("settings.group.account"), items: ACCOUNT_SECTIONS },
  {
    // Named only among several: with one there is no other to tell it from.
    title:
      session.workspaces.length > 1
        ? t("settings.group.workspace_named", { name: workspace.value?.name ?? "" })
        : t("settings.group.workspace"),
    items: WORKSPACE_SECTIONS,
  },
]);

function focusWindow(event: Event) {
  event.preventDefault();
  (document.querySelector(".ui-settings") as HTMLElement | null)?.focus();
}
</script>

<template>
  <DialogRoot v-model:open="open">
    <DialogPortal>
      <DialogOverlay class="ui-dialog-overlay" />
      <!-- Opened, the window itself takes the focus, not its first item: a ring
           there would show a keyboard focus nobody made. Tab goes on from it. -->
      <DialogContent
        v-if="current"
        class="ui-settings"
        :class="{ listing }"
        tabindex="-1"
        :aria-describedby="undefined"
        @open-auto-focus="focusWindow"
      >
        <nav class="ui-settings-nav">
          <DialogClose as-child>
            <UiButton icon size="sm" class="ui-settings-nav-close" :aria-label="t('dialog.close')">
              <PhX />
            </UiButton>
          </DialogClose>
          <section v-for="group in groups" :key="group.title" class="ui-settings-group">
            <h3>{{ group.title }}</h3>
            <button
              v-for="item in group.items"
              :key="item"
              type="button"
              :class="{ current: item === current }"
              @click="go(item)"
            >
              <component :is="icons[item]" class="ui-settings-icon" />
              {{ t(`settings.section.${item}`) }}
            </button>
          </section>
          <!-- At the foot, quietly: the terms, the privacy policy, the
               version. -->
          <footer class="ui-settings-legal">
            <p>
              <RouterLink :to="{ name: 'terms' }">{{ t("auth.terms") }}</RouterLink>
              <span aria-hidden="true"> · </span>
              <RouterLink :to="{ name: 'privacy' }">{{ t("auth.privacy") }}</RouterLink>
            </p>
            <p>v{{ version }}</p>
          </footer>
        </nav>
        <div class="ui-settings-body">
          <header class="ui-settings-head">
            <UiButton
              icon
              size="sm"
              class="ui-settings-back"
              :aria-label="t('settings.all_sections')"
              @click="listing = true"
            >
              <PhCaretLeft />
            </UiButton>
            <DialogTitle class="ui-settings-title">
              {{ t(`settings.section.${current}`) }}
            </DialogTitle>
            <DialogClose as-child>
              <UiButton icon size="sm" :aria-label="t('dialog.close')"><PhX /></UiButton>
            </DialogClose>
          </header>
          <component :is="sections[current]" :key="current" />
        </div>
      </DialogContent>
    </DialogPortal>
  </DialogRoot>
</template>

<style>
/* Unscoped: content is portalled to body. */
.ui-settings:focus {
  outline: none;
}
.ui-settings {
  position: fixed;
  top: 50%;
  left: 50%;
  z-index: 21;
  display: grid;
  grid-template-columns: 220px minmax(0, 1fr);
  width: min(920px, calc(100vw - 32px));
  height: min(640px, calc(100vh - 64px));
  translate: -50% -50%;
  overflow: hidden;
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  box-shadow: var(--surface-shadow-lg);
}
.ui-settings-nav {
  display: flex;
  flex-direction: column;
  gap: var(--space-4);
  padding: var(--space-4) var(--space-2);
  overflow-y: auto;
  border-right: 1px solid var(--rule);
  background: var(--hover);
}
.ui-settings-group {
  display: flex;
  flex-direction: column;
}
.ui-settings-group h3 {
  margin: 0 0 var(--space-1);
  padding: 0 var(--space-2);
  overflow: hidden;
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 500;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.ui-settings-group button {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  padding: 6px var(--space-2);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--fg);
  font: inherit;
  text-align: left;
  cursor: pointer;
}
.ui-settings-group button:hover {
  background: var(--hover-strong);
}
.ui-settings-icon {
  flex: none;
  color: var(--muted);
}
.ui-settings-group button.current .ui-settings-icon {
  color: var(--fg);
}
.ui-settings-group button.current {
  background: var(--raised);
  font-weight: 500;
}
.ui-settings-legal {
  margin-top: auto;
  padding: 0 var(--space-2);
  color: var(--muted);
  font-size: var(--text-meta);
}
.ui-settings-legal p {
  margin: 0;
}
.ui-settings-legal a {
  color: inherit;
  text-decoration: none;
}
.ui-settings-legal a:hover {
  color: var(--fg);
}
.ui-settings-body {
  padding: var(--space-4) var(--space-5) var(--space-5);
  overflow-y: auto;
}
.ui-settings-head {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: var(--space-2);
  margin-bottom: var(--space-4);
}
.ui-settings-title {
  margin: 0;
  font-size: var(--text-lg);
  font-weight: 600;
}
/* Unscoped, over UiButton's own display: shown only on a narrow screen. */
.ui-settings .ui-settings-nav-close,
.ui-settings .ui-settings-back {
  display: none;
}
/* Narrow: the whole screen, the list of sections or one of them. */
@media (max-width: 699px) {
  .ui-settings {
    inset: 0;
    grid-template-columns: minmax(0, 1fr);
    width: auto;
    height: auto;
    translate: none;
    border: 0;
    border-radius: 0;
  }
  .ui-settings-nav {
    display: none;
    border-right: 0;
  }
  .ui-settings.listing .ui-settings-nav {
    display: flex;
  }
  .ui-settings.listing .ui-settings-body {
    display: none;
  }
  .ui-settings .ui-settings-nav-close {
    display: inline-flex;
    align-self: flex-end;
  }
  .ui-settings .ui-settings-back {
    display: inline-flex;
  }
  .ui-settings-title {
    flex: 1;
  }
  .ui-settings-body {
    padding: var(--space-3) var(--space-4) var(--space-5);
  }
}
</style>
