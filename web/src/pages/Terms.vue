<script setup lang="ts">
import LegalPage from "@/legal/LegalPage.vue";

// The terms of use, minimal: what the service is, who answers for what,
// how it ends. The facts here follow the code (deleting a workspace, the
// rates being estimates); a change there is a change here.
</script>

<template>
  <LegalPage title="Terms of Use" updated="November 25, 2026">
    <p>
      These terms apply to networth (networth.money), a service for keeping track of your money:
      accounts, transactions, debts and recurring payments, alone or with the people you invite.
      networth is a personal, non-commercial project run by
      <a href="https://github.com/azabroflovski">azabroflovski</a>: it is free, has no ads and sells
      nothing. By creating an account or using networth you agree to these terms.
    </p>

    <h2>Your account</h2>
    <p>
      You sign in with your email address (by a code sent to it, or a password if you set one) or
      with Google or GitHub. Keep access to your email and to those accounts safe: whoever has it
      can sign in as you. You are responsible for what is done in your account.
    </p>

    <h2>Workspaces and members</h2>
    <p>
      Your records live in a workspace. The owner of a workspace can invite people to it; every
      member sees its records and can change them, and every change is kept in the workspace's
      activity log. Invite only people you trust with that information.
    </p>

    <h2>Your data</h2>
    <p>
      What you enter stays yours. We use it only to run networth for you, as described in the
      <RouterLink :to="{ name: 'privacy' }">Privacy Policy</RouterLink>. We do not sell it and do
      not show ads.
    </p>

    <h2>Not financial advice</h2>
    <p>
      networth shows the figures you enter and sums of them. Amounts converted between currencies
      are estimates at the exchange rates we have; they may differ from what a bank would give.
      Nothing in networth is financial, tax or legal advice, and decisions you make with it are your
      own.
    </p>

    <h2>The service as it is</h2>
    <p>
      networth is provided as it is and as available. We work to keep it running and your data safe,
      but we cannot promise it will always be available or free of errors. To the extent the law
      allows, we are not liable for indirect losses or for losses caused by records you entered.
    </p>

    <h2>Ending</h2>
    <p>
      You can stop using networth at any time. A workspace can be deleted in its settings; it is
      kept for 7 days in case you change your mind, then deleted for good. To delete your account,
      write to us. We may suspend an account used to break the law or to harm the service or other
      people.
    </p>

    <h2>Changes</h2>
    <p>
      We may update these terms. The date above shows the last change; for a change that matters, we
      will let you know in the app before it applies.
    </p>

    <h2>Law and contact</h2>
    <p>
      These terms are governed by the laws of the Republic of Uzbekistan. Questions:
      <a href="mailto:support@networth.money">support@networth.money</a>.
    </p>
  </LegalPage>
</template>
