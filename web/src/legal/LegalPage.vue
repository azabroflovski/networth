<script setup lang="ts">
import { PhArrowLeft } from "@phosphor-icons/vue";
import { RouterLink, useRouter } from "vue-router";
import AppLogo from "@/app/AppLogo.vue";
import UiButton from "@/ui/UiButton.vue";

// The terms and the privacy policy: a page of plain text in one narrow
// column, open to everyone, signed in or not. In English only.
defineProps<{ title: string; updated: string }>();
const year = new Date().getFullYear();

// Back where one came from (the sign-in, the settings); opened by a link
// from elsewhere, to the app.
const router = useRouter();
function back() {
  if (window.history.state?.back) router.back();
  else router.push("/");
}
</script>

<template>
  <main class="legal">
    <UiButton variant="quiet" size="sm" class="back" @click="back"><PhArrowLeft /> Back</UiButton>
    <RouterLink to="/" class="home" aria-label="networth"><AppLogo /></RouterLink>
    <h1>{{ title }}</h1>
    <p class="updated">Last updated {{ updated }}</p>
    <article class="text"><slot /></article>
    <footer class="foot">
      <RouterLink :to="{ name: 'terms' }" class="ui-quiet-line">Terms</RouterLink>
      <RouterLink :to="{ name: 'privacy' }" class="ui-quiet-line">Privacy</RouterLink>
      <span>© {{ year }} networth</span>
    </footer>
  </main>
</template>

<style scoped>
.legal {
  width: min(640px, 100%);
  margin: 0 auto;
  padding: var(--space-6) var(--space-4);
  line-height: 1.6;
}
/* Its words in line with the text under it. */
.back {
  display: flex;
  margin: 0 0 var(--space-5) calc(-1 * var(--space-2));
}
.home {
  display: inline-block;
  margin-bottom: var(--space-6);
  text-decoration: none;
}
h1 {
  margin: 0;
  font-size: var(--text-xl);
  font-weight: 600;
}
.updated {
  margin: var(--space-1) 0 var(--space-5);
  color: var(--muted);
  font-size: var(--text-sm);
}
.text :deep(h2) {
  margin: var(--space-5) 0 var(--space-2);
  font-size: var(--text-lg);
  font-weight: 600;
}
.text :deep(p),
.text :deep(ul) {
  margin: 0 0 var(--space-3);
}
.text :deep(ul) {
  padding-left: var(--space-5);
}
.text :deep(li) {
  margin-bottom: var(--space-1);
}
.foot {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-1) var(--space-4);
  margin-top: var(--space-6);
  padding-top: var(--space-4);
  border-top: 1px solid var(--rule);
  color: var(--muted);
  font-size: var(--text-sm);
}
</style>
