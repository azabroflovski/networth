<template>
  <!-- The app's mark (the favicon's shape, in the accent colour) and name:
       on the screens without the sidebar, so one knows where one signs in. -->
  <span class="logo">
    <svg viewBox="0 0 32 32" width="28" height="28" aria-hidden="true">
      <rect width="32" height="32" rx="8" fill="var(--accent)" />
      <path
        d="M10.5 23V14.5a5.5 5.5 0 0 1 11 0V23"
        fill="none"
        stroke="var(--accent-fg)"
        stroke-width="3.2"
        stroke-linecap="round"
      />
    </svg>
    networth
  </span>
</template>

<style scoped>
.logo {
  display: inline-flex;
  align-items: center;
  gap: var(--space-2);
  color: var(--fg);
  font-size: 1.25rem;
  font-weight: 600;
  letter-spacing: var(--tracking-tight);
}
</style>
