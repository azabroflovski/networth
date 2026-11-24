<script setup lang="ts">
import LegalPage from "@/legal/LegalPage.vue";

// The privacy policy, minimal and true to the code: what is stored and why,
// who else touches it, how long it is kept. A new field, cookie or service
// that receives data is a change here too.
</script>

<template>
  <LegalPage title="Privacy Policy" updated="November 25, 2026">
    <p>
      This policy explains what networth (networth.money) keeps about you, why, and what you can do
      about it. networth is a personal, non-commercial project run by
      <a href="https://github.com/azabroflovski">azabroflovski</a>, who is responsible for your data
      and answers at <a href="mailto:support@networth.money">support@networth.money</a>. It runs on
      servers in Germany (European Union).
    </p>
    <p class="short">
      In short: we do not use analytics or advertising trackers, do not sell your data and do not
      show ads.
    </p>

    <h2>What we keep</h2>
    <ul>
      <li>
        <strong>Your account:</strong> email address, name, language, and a password if you set one
        (stored only as a hash).
      </li>
      <li>
        <strong>Sign-in with Google or GitHub:</strong> the account identifier and email address the
        provider gives us, to know it is you.
      </li>
      <li>
        <strong>What you enter:</strong> accounts and balances, transactions, categories, tags,
        limits, recurring payments, debts and the names of people you record them with,
        descriptions.
      </li>
      <li>
        <strong>The activity log:</strong> who changed what in a workspace and when, so its members
        can see the history.
      </li>
      <li>
        <strong>Sessions:</strong> the browser and device you sign in from, your IP address and when
        the session was last used, to keep your account secure and to show your active sessions.
      </li>
      <li><strong>Sign-in codes:</strong> kept as a hash for 10 minutes, until used.</li>
    </ul>

    <h2>Who else handles it</h2>
    <ul>
      <li>The hosting provider that runs our servers in Germany.</li>
      <li>An email delivery provider, to send sign-in codes to your address.</li>
      <li>Google or GitHub, only if you choose to sign in with them.</li>
      <li>The members of a workspace you share, who see its records.</li>
    </ul>
    <p>
      Exchange rates are fetched from central banks (the Central Bank of Uzbekistan, the European
      Central Bank); no data about you is sent to them.
    </p>

    <h2>Cookies and your browser</h2>
    <p>
      One cookie keeps you signed in, for up to 30 days; another lives for 10 minutes while you sign
      in with Google or GitHub. Your browser also keeps your preferences: language, theme, density
      and the last workspace you opened. There are no tracking cookies.
    </p>

    <h2>How long</h2>
    <p>
      Your account and records are kept while your account exists. Sessions end after 30 days. A
      deleted workspace is kept for 7 days in case you change your mind, then deleted with its
      records.
    </p>

    <h2>Your choices</h2>
    <p>
      You can see and correct your data in the app, end sessions in your profile and delete a
      workspace in its settings. To delete your account or get a copy of your data, write to
      <a href="mailto:support@networth.money">support@networth.money</a>; we answer within 30 days.
      If you live in the European Union, you also have the rights the GDPR gives you, including
      complaining to your data protection authority.
    </p>

    <h2>Security</h2>
    <p>
      Connections are encrypted; passwords, sign-in codes and session tokens are stored only as
      hashes.
    </p>

    <h2>Children</h2>
    <p>networth is not meant for people under 16.</p>

    <h2>Changes and contact</h2>
    <p>
      We may update this policy; the date above shows the last change, and for a change that matters
      we will let you know in the app. Questions:
      <a href="mailto:support@networth.money">support@networth.money</a>.
    </p>
  </LegalPage>
</template>

<style scoped>
/* The short of it, first: set apart from the text around it. */
.short {
  padding: var(--space-3) var(--space-4);
  border-radius: var(--radius);
  background: var(--hover);
  font-weight: 500;
}
</style>
