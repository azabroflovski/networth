<script setup lang="ts">
import { PhEye, PhEyeSlash } from "@phosphor-icons/vue";
import { ref } from "vue";
import { t } from "@/lib/i18n";
import UiButton from "@/ui/UiButton.vue";
import UiField from "@/ui/UiField.vue";
import UiLink from "@/ui/UiLink.vue";
import UiTextField from "@/ui/UiTextField.vue";

// The first step: the email, and the way in by it, a code (the default) or
// the password, switched by the caption's link.
defineProps<{ error?: string }>();
const email = defineModel<string>("email", { required: true });
const password = defineModel<string>("password", { required: true });
const withPassword = defineModel<boolean>("withPassword", { required: true });
const visible = ref(false);
</script>

<template>
  <div class="email">
    <UiField :label="t('auth.email')" :error="error">
      <UiTextField
        v-model="email"
        type="email"
        autocomplete="email"
        spellcheck="false"
        :enterkeyhint="withPassword ? undefined : 'go'"
        :placeholder="t('auth.email_placeholder')"
        :invalid="!!error"
      />
    </UiField>
    <UiLink class="other-way" @click="withPassword = !withPassword">
      {{ withPassword ? t("auth.with_code") : t("auth.with_password") }}
    </UiLink>
  </div>

  <UiField v-if="withPassword" :label="t('auth.password')">
    <span class="secret">
      <UiTextField
        v-model="password"
        class="secret-input"
        :type="visible ? 'text' : 'password'"
        autocomplete="current-password"
        enterkeyhint="go"
        :placeholder="t('auth.password_placeholder')"
      />
      <UiButton
        icon
        size="sm"
        class="eye"
        :aria-label="visible ? t('auth.hide_password') : t('auth.show_password')"
        v-tip="visible ? t('auth.hide_password') : t('auth.show_password')"
        @click="visible = !visible"
      >
        <PhEyeSlash v-if="visible" />
        <PhEye v-else />
      </UiButton>
    </span>
  </UiField>
</template>

<style scoped>
/* The other way in sits on the caption's line, at its end: outside the
   <label>, which would else name the link instead of the field. */
.email {
  position: relative;
}
.other-way {
  position: absolute;
  top: 0;
  right: 0;
  font-size: var(--text-sm);
}
.secret {
  position: relative;
  display: block;
}
.secret-input {
  padding-right: 36px;
}
/* In the field, at its end: placed here, its look is UiButton's. */
.eye {
  position: absolute;
  top: 50%;
  right: 4px;
  translate: 0 -50%;
}
</style>
